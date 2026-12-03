drop policy if exists messages_update_own on public.messages;
create policy messages_update_own on public.messages for update to authenticated
using (sender_user_id=auth.uid())
with check (sender_user_id=auth.uid());
drop policy if exists messages_delete_own on public.messages;
create policy messages_delete_own on public.messages for delete to authenticated
using (sender_user_id=auth.uid());
