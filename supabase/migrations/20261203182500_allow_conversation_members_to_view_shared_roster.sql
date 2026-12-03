create or replace function private.is_conversation_member(target_conversation_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = target_conversation_id
      and cm.user_id = auth.uid()
  );
$$;

grant usage on schema private to authenticated;
grant execute on function private.is_conversation_member(uuid) to authenticated;

drop policy if exists members_select_self on public.conversation_members;
create policy members_select_self on public.conversation_members
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.is_conversation_member(conversation_id)
);
