drop policy if exists "message_reactions_suspension_lockout" on public.message_reactions;
create policy "message_reactions_suspension_lockout" on public.message_reactions
as restrictive for all to authenticated
using (not private.current_user_is_suspended())
with check (not private.current_user_is_suspended());

drop policy if exists "message_receipts_suspension_lockout" on public.message_receipts;
create policy "message_receipts_suspension_lockout" on public.message_receipts
as restrictive for all to authenticated
using (not private.current_user_is_suspended())
with check (not private.current_user_is_suspended());

create index if not exists message_reactions_user_idx on public.message_reactions(user_id);
