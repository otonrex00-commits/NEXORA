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

  if p_conversation_id is not null then
    if not (
      exists(select 1 from public.conversation_members m where m.conversation_id = p_conversation_id and m.user_id = v_user)
      and exists(select 1 from public.conversation_members m where m.conversation_id = p_conversation_id and m.user_id = p_opponent_user_id)
    ) then raise exception 'Both players must belong to the selected chat'; end if;
  elsif not exists (
    select 1 from public.follows f1
    join public.follows f2 on f2.follower_user_id = f1.followed_user_id
      and f2.followed_user_id = f1.follower_user_id
    where f1.follower_user_id = v_user and f1.followed_user_id = p_opponent_user_id
  ) then
    raise exception 'Challenges without a chat are limited to mutual friends';
  end if;

  if exists (
    select 1 from public.blocked_users b
    where (b.blocker_user_id = v_user and b.blocked_user_id = p_opponent_user_id)
       or (b.blocker_user_id = p_opponent_user_id and b.blocked_user_id = v_user)
  ) or exists (
    select 1 from public.user_blocks b
    where (b.blocker_user_id = v_user and b.blocked_user_id = p_opponent_user_id)
       or (b.blocker_user_id = p_opponent_user_id and b.blocked_user_id = v_user)
  ) then raise exception 'Challenges are unavailable for this account relationship'; end if;

  select count(*) into v_recent_count from public.game_challenges
    where challenger_user_id = v_user and created_at > now() - interval '1 hour';
  if v_recent_count >= 20 then raise exception 'Challenge limit reached. Try again later'; end if;
  if exists (
    select 1 from public.game_challenges
    where challenger_user_id = v_user and challenged_user_id = p_opponent_user_id
      and status = 'pending' and created_at > now() - interval '15 minutes'
  ) then raise exception 'A recent challenge to this player is still pending'; end if;

  insert into public.game_challenges(game_key, challenger_user_id, challenged_user_id, conversation_id)
  values (p_game_key, v_user, p_opponent_user_id, p_conversation_id)
  returning id into v_challenge;

  if p_conversation_id is not null then
    insert into public.messages(conversation_id, sender_user_id, message_type, body)
    values (p_conversation_id, v_user, 'game_invite',
      jsonb_build_object('challenge_id', v_challenge, 'game_key', p_game_key, 'status', 'pending', 'challenged_user_id', p_opponent_user_id)::text);
  end if;

  insert into public.notifications(recipient_user_id, actor_user_id, entity_id, notification_type, title, body)
  values (p_opponent_user_id, v_user, v_challenge, 'game_challenge',
    'Game challenge', 'You have been challenged to play ' || upper(replace(p_game_key, '_', ' ')) || '.');
  return v_challenge;
end;
$$;

revoke all on function public.create_game_challenge(uuid,text,uuid) from public, anon;
grant execute on function public.create_game_challenge(uuid,text,uuid) to authenticated;
