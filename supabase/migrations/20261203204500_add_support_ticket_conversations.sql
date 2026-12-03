-- Persistent two-way support conversation history
create table if not exists public.support_ticket_messages (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.support_tickets(id) on delete cascade,
  sender_user_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 5000),
  created_at timestamptz not null default now()
);
create index if not exists support_ticket_messages_ticket_created
  on public.support_ticket_messages(ticket_id, created_at);
alter table public.support_ticket_messages enable row level security;
grant select, insert on public.support_ticket_messages to authenticated;

create policy support_messages_read_owner on public.support_ticket_messages
  for select to authenticated
  using (exists (
    select 1 from public.support_tickets t
    where t.id = ticket_id and t.owner_user_id = (select auth.uid())
  ));
create policy support_messages_read_staff on public.support_ticket_messages
  for select to authenticated
  using (private.has_platform_role(array['owner','admin','support']));
create policy support_messages_insert_owner on public.support_ticket_messages
  for insert to authenticated
  with check (
    sender_user_id = (select auth.uid())
    and exists (
      select 1 from public.support_tickets t
      where t.id = ticket_id
        and t.owner_user_id = (select auth.uid())
        and t.status not in ('resolved','closed')
    )
  );
create policy support_messages_insert_staff on public.support_ticket_messages
  for insert to authenticated
  with check (
    private.has_platform_role(array['owner','admin','support'])
    and sender_user_id = (select auth.uid())
  );
