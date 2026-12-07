create schema if not exists private;

create table if not exists public.game_challenges (
  id uuid primary key default gen_random_uuid(),
  game_key text not null check (game_key in ('duel','nexora_match','blast','words')),
  challenger_user_id uuid not null references auth.users(id) on delete cascade,
  challenged_user_id uuid not null references auth.users(id) on delete cascade,
  conversation_id uuid references public.conversations(id) on delete set null,
  status text not null default 'pending' check (status in ('pending','accepted','declined','completed','expired','cancelled')),
  expires_at timestamptz not null default (now() + interval '48 hours'),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  completed_at timestamptz,
  check (challenger_user_id <> challenged_user_id)
);
create index if not exists game_challenges_challenger_created_idx on public.game_challenges(challenger_user_id, created_at desc);
create index if not exists game_challenges_challenged_status_idx on public.game_challenges(challenged_user_id, status, created_at desc);

create table if not exists public.game_scores (
  id uuid primary key default gen_random_uuid(),
  challenge_id uuid references public.game_challenges(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  game_key text not null check (game_key in ('duel','nexora_match','blast','words')),
  score integer not null check (score >= 0 and score <= 10000000),
  score_status text not null default 'provisional' check (score_status in ('provisional','verified','rejected')),
  submitted_at timestamptz not null default now(),
  unique(challenge_id, user_id)
);
create index if not exists game_scores_leaderboard_idx on public.game_scores(game_key, score_status, score desc, submitted_at desc);
create index if not exists game_scores_user_idx on public.game_scores(user_id, submitted_at desc);

create table if not exists public.game_reward_ledger (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  challenge_id uuid references public.game_challenges(id) on delete set null,
  reward_key text not null,
  points integer not null check (points > 0 and points <= 1000),
  created_at timestamptz not null default now(),
  unique(user_id, challenge_id, reward_key)
);
create index if not exists game_reward_ledger_user_created_idx on public.game_reward_ledger(user_id, created_at desc);

alter table public.game_challenges enable row level security;
alter table public.game_scores enable row level security;
alter table public.game_reward_ledger enable row level security;

drop policy if exists game_challenges_participant_read on public.game_challenges;
create policy game_challenges_participant_read on public.game_challenges
for select to authenticated
using ((select auth.uid()) in (challenger_user_id, challenged_user_id));

drop policy if exists game_scores_participant_read on public.game_scores;
create policy game_scores_participant_read on public.game_scores
for select to authenticated
using (exists (
  select 1 from public.game_challenges c
  where c.id = challenge_id
    and (select auth.uid()) in (c.challenger_user_id, c.challenged_user_id)
));

drop policy if exists game_rewards_owner_read on public.game_reward_ledger;
create policy game_rewards_owner_read on public.game_reward_ledger
for select to authenticated using ((select auth.uid()) = user_id);

revoke all on public.game_challenges, public.game_scores, public.game_reward_ledger from anon, authenticated;
grant select on public.game_challenges, public.game_scores, public.game_reward_ledger to authenticated;

-- Game invitations are first-class chat messages.
alter table public.messages drop constraint if exists messages_message_type_check;
alter table public.messages add constraint messages_message_type_check
  check (message_type = any (array[
    'text'::text, 'image'::text, 'video'::text, 'audio'::text,
    'file'::text, 'system'::text, 'game_invite'::text
  ]));

create or replace function public.create_game_challenge(
  p_opponent_user_id uuid,
  p_game_key text,
  p_conversation_id uuid default null
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_challenge uuid;
  v_recent_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_user::text, 1));
  if p_opponent_user_id is null or p_opponent_user_id = v_user then raise exception 'Choose another player'; end if;
  if p_game_key not in ('duel','nexora_match','blast','words') then raise exception 'Unsupported game'; end if;
  if not exists (
    select 1 from public.follows f1
    join public.follows f2 on f2.follower_user_id = f1.followed_user_id
      and f2.followed_user_id = f1.follower_user_id
    where f1.follower_user_id = v_user and f1.followed_user_id = p_opponent_user_id
  ) then raise exception 'Challenges are limited to mutual friends'; end if;
  if exists (
    select 1 from public.blocked_users b
    where (b.blocker_user_id = v_user and b.blocked_user_id = p_opponent_user_id)
       or (b.blocker_user_id = p_opponent_user_id and b.blocked_user_id = v_user)
  ) or exists (
    select 1 from public.user_blocks b
    where (b.blocker_user_id = v_user and b.blocked_user_id = p_opponent_user_id)
       or (b.blocker_user_id = p_opponent_user_id and b.blocked_user_id = v_user)
  ) then raise exception 'Challenges are unavailable for this account relationship'; end if;
  select count(*) into v_recent_count
    from public.game_challenges
    where challenger_user_id = v_user
      and created_at > now() - interval '1 hour';
  if v_recent_count >= 20 then raise exception 'Challenge limit reached. Try again later'; end if;
  if exists (
    select 1 from public.game_challenges
    where challenger_user_id = v_user
      and challenged_user_id = p_opponent_user_id
      and status = 'pending'
      and created_at > now() - interval '15 minutes'
  ) then raise exception 'A recent challenge to this friend is still pending'; end if;
  if p_conversation_id is not null and not (
    exists(select 1 from public.conversation_members m where m.conversation_id = p_conversation_id and m.user_id = v_user)
    and exists(select 1 from public.conversation_members m where m.conversation_id = p_conversation_id and m.user_id = p_opponent_user_id)
  ) then raise exception 'Both players must belong to the selected chat'; end if;

  insert into public.game_challenges(game_key, challenger_user_id, challenged_user_id, conversation_id)
  values (p_game_key, v_user, p_opponent_user_id, p_conversation_id)
  returning id into v_challenge;

  if p_conversation_id is not null then
    insert into public.messages(conversation_id, sender_user_id, message_type, body)
    values (
      p_conversation_id, v_user, 'game_invite',
      jsonb_build_object('challenge_id', v_challenge, 'game_key', p_game_key, 'status', 'pending', 'challenged_user_id', p_opponent_user_id)::text
    );
  end if;

  insert into public.notifications(
    recipient_user_id, actor_user_id, entity_id, notification_type, title, body
  ) values (
    p_opponent_user_id, v_user, v_challenge, 'game_challenge',
    'Game challenge', 'You have been challenged to play ' || upper(replace(p_game_key, '_', ' ')) || '.'
  );

  return v_challenge;
end;
$$;

create or replace function public.respond_game_challenge(
  p_challenge_id uuid,
  p_accept boolean
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_status text;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  update public.game_challenges
    set status = case when p_accept then 'accepted' else 'declined' end,
        responded_at = now()
    where id = p_challenge_id
      and challenged_user_id = v_user
      and status = 'pending'
      and expires_at > now()
    returning status into v_status;
  if v_status is null then raise exception 'Challenge unavailable or already answered'; end if;
  return v_status;
end;
$$;

create or replace function public.submit_game_score(
  p_challenge_id uuid,
  p_score integer
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_game text;
  v_status text;
  v_count integer;
  v_reward_user uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_score is null or p_score < 0 or p_score > 10000000 then raise exception 'Invalid score'; end if;
  select game_key, status into v_game, v_status
    from public.game_challenges
    where id = p_challenge_id
      and v_user in (challenger_user_id, challenged_user_id)
      and expires_at > now()
    for update;
  if v_game is null or v_status <> 'accepted' then raise exception 'Challenge is not active'; end if;

  insert into public.game_scores(challenge_id, user_id, game_key, score)
  values (p_challenge_id, v_user, v_game, p_score)
  on conflict (challenge_id, user_id) do nothing;
  if not found then raise exception 'A score was already submitted for this challenge'; end if;

  select count(*) into v_count from public.game_scores where challenge_id = p_challenge_id;
  if v_count = 2 then
    update public.game_challenges set status = 'completed', completed_at = now()
      where id = p_challenge_id;
    for v_reward_user in
      select gs.user_id from public.game_scores gs where gs.challenge_id = p_challenge_id
    loop
      perform pg_advisory_xact_lock(hashtextextended(v_reward_user::text, 3));
      if (select coalesce(sum(r.points), 0)
          from public.game_reward_ledger r
          where r.user_id = v_reward_user
            and r.created_at >= date_trunc('day', now())) <= 225 then
        insert into public.game_reward_ledger(user_id, challenge_id, reward_key, points)
        values (v_reward_user, p_challenge_id, 'challenge_participation', 25)
        on conflict do nothing;
      end if;
    end loop;
  end if;
  return case when v_count = 2 then 'completed' else 'score_recorded' end;
end;
$$;

revoke all on function public.create_game_challenge(uuid,text,uuid) from public, anon;
revoke all on function public.respond_game_challenge(uuid,boolean) from public, anon;
revoke all on function public.submit_game_score(uuid,integer) from public, anon;
grant execute on function public.create_game_challenge(uuid,text,uuid) to authenticated;
grant execute on function public.respond_game_challenge(uuid,boolean) to authenticated;
grant execute on function public.submit_game_score(uuid,integer) to authenticated;

create or replace function public.submit_solo_game_score(
  p_game_key text,
  p_score integer
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_recent_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_user::text, 2));
  if p_game_key not in ('duel','nexora_match','blast','words') then raise exception 'Unsupported game'; end if;
  if p_score is null or p_score < 0 or p_score > 10000000 then raise exception 'Invalid score'; end if;
  select count(*) into v_recent_count
    from public.game_scores
    where user_id = v_user and challenge_id is null
      and submitted_at > now() - interval '1 hour';
  if v_recent_count >= 20 then raise exception 'Score submission limit reached. Try again later'; end if;
  insert into public.game_scores(challenge_id, user_id, game_key, score, score_status)
    values (null, v_user, p_game_key, p_score, 'provisional');
  return 'score_recorded';
end;
$$;
revoke all on function public.submit_solo_game_score(text,integer) from public, anon;
grant execute on function public.submit_solo_game_score(text,integer) to authenticated;

create or replace function public.get_my_game_reward_balance()
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(points), 0)::bigint
  from public.game_reward_ledger
  where user_id = auth.uid();
$$;
revoke all on function public.get_my_game_reward_balance() from public, anon;
grant execute on function public.get_my_game_reward_balance() to authenticated;

create or replace function public.get_game_leaderboard(
  p_game_key text,
  p_scope text default 'global',
  p_limit integer default 50
) returns table (
  user_id uuid,
  username text,
  display_name text,
  avatar_path text,
  total_score bigint,
  games_played bigint,
  last_played_at timestamptz,
  score_is_provisional boolean
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_game_key not in ('duel','nexora_match','blast','words') then raise exception 'Unsupported game'; end if;
  if p_scope not in ('global','friends') then raise exception 'Unsupported leaderboard scope'; end if;
  return query
    select p.id, p.username, p.display_name, p.avatar_path,
           sum(gs.score)::bigint, count(*)::bigint, max(gs.submitted_at),
           bool_or(gs.score_status <> 'verified')
    from public.game_scores gs
    left join public.game_challenges c on c.id = gs.challenge_id
    join public.profiles p on p.id = gs.user_id
    where gs.game_key = p_game_key
      and (gs.challenge_id is null or c.status = 'completed')
      and gs.score_status in ('provisional','verified')
      and (p_scope = 'friends' and (
        p.id = v_user or exists (
          select 1 from public.follows a
          join public.follows b on b.follower_user_id = a.followed_user_id
            and b.followed_user_id = a.follower_user_id
          where a.follower_user_id = v_user and a.followed_user_id = p.id
        )
      ) or p_scope = 'global' and (coalesce(p.account_private, false) = false or p.id = v_user))
      and not exists (
        select 1 from public.blocked_users b
        where (b.blocker_user_id = v_user and b.blocked_user_id = p.id)
           or (b.blocker_user_id = p.id and b.blocked_user_id = v_user)
      )
      and not exists (
        select 1 from public.user_blocks b
        where (b.blocker_user_id = v_user and b.blocked_user_id = p.id)
           or (b.blocker_user_id = p.id and b.blocked_user_id = v_user)
      )
    group by p.id, p.username, p.display_name, p.avatar_path
    order by sum(gs.score) desc, count(*) desc, max(gs.submitted_at) asc
    limit greatest(1, least(coalesce(p_limit, 50), 100));
end;
$$;

revoke all on function public.get_game_leaderboard(text,text,integer) from public, anon;
grant execute on function public.get_game_leaderboard(text,text,integer) to authenticated;

alter table public.messages drop constraint if exists messages_message_type_check;
alter table public.messages add constraint messages_message_type_check
check (message_type = any (array['text','image','video','audio','file','system','game_invite']::text[]));
