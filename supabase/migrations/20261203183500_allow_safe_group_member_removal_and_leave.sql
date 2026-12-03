create policy "group_creator_remove_members_or_member_leave"
on public.conversation_members
for delete
to authenticated
using (
  (
    user_id = (select auth.uid())
    and user_id <> (
      select c.created_by
      from public.conversations c
      where c.id = conversation_members.conversation_id
    )
  )
  or exists (
    select 1
    from public.conversations c
    where c.id = conversation_members.conversation_id
      and c.created_by = (select auth.uid())
      and c.conversation_type = 'group'
      and conversation_members.user_id <> (select auth.uid())
  )
);
