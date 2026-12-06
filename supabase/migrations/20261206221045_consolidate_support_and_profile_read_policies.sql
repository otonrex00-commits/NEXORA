-- Merge equivalent owner/staff permissions without changing access outcomes.
drop policy if exists profiles_public_select on public.profiles;
drop policy if exists profiles_select_own on public.profiles;
create policy profiles_visible_or_own_select on public.profiles
for select to authenticated
using (id = (select auth.uid()) or not private.nexora_pair_is_blocked((select auth.uid()), id));

drop policy if exists support_messages_insert_owner on public.support_ticket_messages;
drop policy if exists support_messages_insert_staff on public.support_ticket_messages;
create policy support_messages_insert_owner_or_staff on public.support_ticket_messages
for insert to authenticated
with check (
  sender_user_id = (select auth.uid())
  and (
    private.has_platform_role(ARRAY['owner'::text,'admin'::text,'support'::text])
    or exists (
      select 1 from public.support_tickets t
      where t.id = support_ticket_messages.ticket_id
        and t.owner_user_id = (select auth.uid())
        and t.status <> all (ARRAY['resolved'::text,'closed'::text])
    )
  )
);

drop policy if exists support_messages_read_owner on public.support_ticket_messages;
drop policy if exists support_messages_read_staff on public.support_ticket_messages;
create policy support_messages_read_owner_or_staff on public.support_ticket_messages
for select to authenticated
using (
  private.has_platform_role(ARRAY['owner'::text,'admin'::text,'support'::text])
  or exists (
    select 1 from public.support_tickets t
    where t.id = support_ticket_messages.ticket_id
      and t.owner_user_id = (select auth.uid())
  )
);

drop policy if exists support_tickets_read_self on public.support_tickets;
drop policy if exists support_tickets_staff_read on public.support_tickets;
create policy support_tickets_read_owner_or_staff on public.support_tickets
for select to authenticated
using (
  owner_user_id = (select auth.uid())
  or private.has_platform_role(ARRAY['owner'::text,'admin'::text,'support'::text])
);
