create table if not exists public.message_requests (
  id uuid primary key default gen_random_uuid(),
  requester_user_id uuid not null references auth.users(id) on delete cascade,
  recipient_user_id uuid not null references auth.users(id) on delete cascade,
  initial_message text not null default 'I would like to connect with you.',
  status text not null default 'pending' check (status in ('pending','accepted','declined','cancelled')),
  conversation_id uuid references public.conversations(id) on delete set null,
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  constraint message_requests_not_self check (requester_user_id <> recipient_user_id)
);

create unique index if not exists message_requests_one_pending_pair
on public.message_requests(requester_user_id, recipient_user_id)
where status = 'pending';
create index if not exists message_requests_recipient_pending
on public.message_requests(recipient_user_id, created_at desc)
where status = 'pending';

alter table public.message_requests enable row level security;
drop policy if exists message_requests_select_participants on public.message_requests;
create policy message_requests_select_participants on public.message_requests
for select to authenticated
using (requester_user_id = (select auth.uid()) or recipient_user_id = (select auth.uid()));
drop policy if exists message_requests_insert_requester on public.message_requests;
create policy message_requests_insert_requester on public.message_requests
for insert to authenticated
with check (
  requester_user_id = (select auth.uid())
  and recipient_user_id <> (select auth.uid())
  and private.nexora_accepts_message_requests(recipient_user_id)
  and not private.nexora_pair_is_blocked((select auth.uid()), recipient_user_id)
  and not exists (select 1 from public.follows f where f.follower_user_id = recipient_user_id and f.followed_user_id = (select auth.uid()))
);
grant select, insert on public.message_requests to authenticated;

create or replace function private.accept_dm_request(p_request_id uuid)
returns uuid language plpgsql security definer
set search_path = pg_catalog, public, private
as $$
declare
  v_request public.message_requests%rowtype;
  v_conversation_id uuid;
begin
  select * into v_request from public.message_requests where id = p_request_id for update;
  if not found then raise exception 'Message request not found.'; end if;
  if v_request.recipient_user_id <> auth.uid() then raise exception 'Only the recipient can accept this request.'; end if;
  if v_request.status <> 'pending' then raise exception 'This request has already been handled.'; end if;
  if private.nexora_pair_is_blocked(v_request.requester_user_id, v_request.recipient_user_id) then
    raise exception 'This conversation is unavailable.';
  end if;
  insert into public.conversations (conversation_type, created_by)
  values ('direct', v_request.requester_user_id) returning id into v_conversation_id;
  insert into public.conversation_members (conversation_id, user_id, member_role)
  values (v_conversation_id, v_request.requester_user_id, 'owner'),
         (v_conversation_id, v_request.recipient_user_id, 'member');
  insert into public.messages (conversation_id, sender_user_id, message_type, body)
  values (v_conversation_id, v_request.requester_user_id, 'text', v_request.initial_message);
  update public.message_requests set status = 'accepted', conversation_id = v_conversation_id, resolved_at = now()
  where id = p_request_id;
  return v_conversation_id;
end;
$$;

create or replace function private.decline_dm_request(p_request_id uuid)
returns boolean language plpgsql security definer
set search_path = pg_catalog, public, private
as $$
begin
  update public.message_requests set status = 'declined', resolved_at = now()
  where id = p_request_id and recipient_user_id = auth.uid() and status = 'pending';
  if not found then raise exception 'Message request not found or already handled.'; end if;
  return true;
end;
$$;
revoke all on function private.accept_dm_request(uuid) from public;
revoke all on function private.decline_dm_request(uuid) from public;
revoke all on function private.accept_dm_request(uuid) from anon;
revoke all on function private.decline_dm_request(uuid) from anon;
grant execute on function private.accept_dm_request(uuid) to authenticated;
grant execute on function private.decline_dm_request(uuid) to authenticated;

create or replace function public.accept_dm_request(p_request_id uuid)
returns uuid language sql security invoker
set search_path = pg_catalog, public, private
as $$ select private.accept_dm_request(p_request_id); $$;
create or replace function public.decline_dm_request(p_request_id uuid)
returns boolean language sql security invoker
set search_path = pg_catalog, public, private
as $$ select private.decline_dm_request(p_request_id); $$;
revoke all on function public.accept_dm_request(uuid) from public;
revoke all on function public.decline_dm_request(uuid) from public;
revoke all on function public.accept_dm_request(uuid) from anon;
revoke all on function public.decline_dm_request(uuid) from anon;
grant execute on function public.accept_dm_request(uuid) to authenticated;
grant execute on function public.decline_dm_request(uuid) to authenticated;

drop policy if exists members_insert_owner on public.conversation_members;
create policy members_insert_owner on public.conversation_members
for insert to authenticated
with check (
  exists (
    select 1 from public.conversations c
    where c.id = conversation_members.conversation_id
      and c.created_by = auth.uid()
      and (
        conversation_members.user_id = auth.uid()
        or (
          not private.nexora_pair_is_blocked(auth.uid(), conversation_members.user_id)
          and (
            c.conversation_type <> 'direct'
            or exists (
              select 1 from public.follows f
              where f.follower_user_id = conversation_members.user_id
                and f.followed_user_id = auth.uid()
            )
          )
        )
      )
  )
);
