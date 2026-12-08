
-- Accepted DUEL invitations automatically create a shared live session.
create or replace function public.respond_game_challenge(
  p_challenge_id uuid,
  p_accept boolean
) returns text
language plpgsql
security definer
set search_path = ''
as $
declare
  v_user uuid := auth.uid();
  v_challenge public.game_challenges;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  update public.game_challenges
    set status = case when p_accept then 'accepted' else 'declined' end,
        responded_at = now()
    where id = p_challenge_id
      and challenged_user_id = v_user
      and status = 'pending'
      and expires_at > now()
    returning * into v_challenge;
  if not found then raise exception 'Challenge unavailable or already answered'; end if;
  if p_accept and v_challenge.game_key = 'duel' then
    insert into public.game_sessions(
      challenge_id, player_x, player_o, current_turn
    ) values (
      v_challenge.id, v_challenge.challenger_user_id,
      v_challenge.challenged_user_id, v_challenge.challenger_user_id
    ) on conflict (challenge_id) do nothing;
  end if;
  return v_challenge.status;
end;
$;
revoke all on function public.respond_game_challenge(uuid,boolean) from public, anon;
grant execute on function public.respond_game_challenge(uuid,boolean) to authenticated;

-- Real-time turn-based DUEL sessions. The challenge remains the invitation record.
create table if not exists public.game_sessions (
  id uuid primary key default gen_random_uuid(),
  challenge_id uuid not null unique references public.game_challenges(id) on delete cascade,
  player_x uuid not null references auth.users(id) on delete cascade,
  player_o uuid not null references auth.users(id) on delete cascade,
  board integer[] not null default array[0,0,0,0,0,0,0,0,0],
  current_turn uuid not null references auth.users(id) on delete cascade,
  status text not null default 'active' check (status in ('active','completed')),
  winner_user_id uuid references auth.users(id) on delete set null,
  move_count integer not null default 0 check (move_count between 0 and 9),
  updated_at timestamptz not null default now(),
  check (player_x <> player_o),
  check (cardinality(board) = 9)
);
create index if not exists game_sessions_player_x_idx on public.game_sessions(player_x, updated_at desc);
create index if not exists game_sessions_player_o_idx on public.game_sessions(player_o, updated_at desc);
alter table public.game_sessions enable row level security;
drop policy if exists game_sessions_participant_read on public.game_sessions;
create policy game_sessions_participant_read on public.game_sessions
for select to authenticated
using ((select auth.uid()) in (player_x, player_o));
revoke all on public.game_sessions from anon, authenticated;
grant select on public.game_sessions to authenticated;

create or replace function public.make_duel_move(
  p_session_id uuid,
  p_cell integer
) returns public.game_sessions
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_session public.game_sessions;
  v_board integer[];
  v_mark integer;
  v_winner integer;
  v_reward_user uuid;
  v_line integer[];
  v_lines integer[][] := array[
    array[1,2,3],array[4,5,6],array[7,8,9],
    array[1,4,7],array[2,5,8],array[3,6,9],
    array[1,5,9],array[3,5,7]
  ];
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_cell is null or p_cell < 0 or p_cell > 8 then raise exception 'Invalid board position'; end if;
  select * into v_session from public.game_sessions
    where id = p_session_id for update;
  if not found or v_user not in (v_session.player_x, v_session.player_o) then
    raise exception 'Game session unavailable';
  end if;
  if v_session.status <> 'active' then raise exception 'Game has ended'; end if;
  if v_session.current_turn <> v_user then raise exception 'Wait for your turn'; end if;
  v_board := v_session.board;
  if v_board[p_cell + 1] <> 0 then raise exception 'That position is occupied'; end if;
  v_mark := case when v_user = v_session.player_x then 1 else 2 end;
  v_board[p_cell + 1] := v_mark;
  v_winner := 0;
  foreach v_line slice 1 in array v_lines loop
    if v_board[v_line[1]] = v_mark
       and v_board[v_line[2]] = v_mark
       and v_board[v_line[3]] = v_mark then
      v_winner := v_mark;
      exit;
    end if;
  end loop;
  update public.game_sessions
    set board = v_board,
        move_count = move_count + 1,
        status = case when v_winner <> 0 or move_count + 1 = 9 then 'completed' else 'active' end,
        winner_user_id = case when v_winner = 1 then player_x when v_winner = 2 then player_o else null end,
        current_turn = case when v_winner <> 0 or move_count + 1 = 9 then current_turn
                            when current_turn = player_x then player_o else player_x end,
        updated_at = now()
    where id = p_session_id
    returning * into v_session;
  if v_session.status = 'completed' then
    -- Trusted DUEL results are calculated from the server-owned board.
    insert into public.game_scores(challenge_id, user_id, game_key, score, score_status)
    values
      (v_session.challenge_id, v_session.player_x, 'duel',
        case when v_session.winner_user_id = v_session.player_x then 3
             when v_session.winner_user_id is null then 1 else 0 end, 'verified'),
      (v_session.challenge_id, v_session.player_o, 'duel',
        case when v_session.winner_user_id = v_session.player_o then 3
             when v_session.winner_user_id is null then 1 else 0 end, 'verified')
    on conflict (challenge_id, user_id) do nothing;

    for v_reward_user in
      select unnest(array[v_session.player_x, v_session.player_o])
    loop
      perform pg_advisory_xact_lock(hashtextextended(v_reward_user::text, 3));
      if (select coalesce(sum(r.points), 0)
          from public.game_reward_ledger r
          where r.user_id = v_reward_user
            and r.created_at >= date_trunc('day', now())) <= 225 then
        insert into public.game_reward_ledger(user_id, challenge_id, reward_key, points)
        values (v_reward_user, v_session.challenge_id, 'challenge_participation', 25)
        on conflict do nothing;
      end if;
    end loop;

    update public.game_challenges
      set status = 'completed', completed_at = now()
      where id = v_session.challenge_id and status = 'accepted';
  end if;
  return v_session;
end;
$$;
revoke all on function public.make_duel_move(uuid,integer) from public, anon;
grant execute on function public.make_duel_move(uuid,integer) to authenticated;

-- Publish session changes for authenticated participants' realtime clients.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'game_sessions'
  ) then
    alter publication supabase_realtime add table public.game_sessions;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'game_challenges'
  ) then
    alter publication supabase_realtime add table public.game_challenges;
  end if;
exception when undefined_object then
  raise notice 'supabase_realtime publication unavailable; enable it before using live DUEL updates';
end;
$$;
