-- Cover the remaining foreign keys used by game challenge/session queries.
create index if not exists game_challenges_conversation_id_idx
  on public.game_challenges(conversation_id)
  where conversation_id is not null;

create index if not exists game_reward_ledger_challenge_id_idx
  on public.game_reward_ledger(challenge_id)
  where challenge_id is not null;

create index if not exists game_sessions_current_turn_idx
  on public.game_sessions(current_turn)
  where current_turn is not null;

create index if not exists game_sessions_winner_user_id_idx
  on public.game_sessions(winner_user_id)
  where winner_user_id is not null;
