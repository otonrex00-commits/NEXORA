alter table public.messages
  add column if not exists reply_to_message_id uuid references public.messages(id) on delete set null,
  add column if not exists view_once boolean not null default false;

create table if not exists public.message_media_views (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.messages(id) on delete cascade,
  viewer_user_id uuid not null references auth.users(id) on delete cascade,
  viewed_at timestamptz not null default now(),
  unique (message_id, viewer_user_id)
);

alter table public.message_media_views enable row level security;
revoke all on public.message_media_views from anon;
grant select, insert on public.message_media_views to authenticated;

drop policy if exists message_media_views_read_self on public.message_media_views;
create policy message_media_views_read_self
on public.message_media_views for select to authenticated
using (viewer_user_id = (select auth.uid()));

drop policy if exists message_media_views_insert_member on public.message_media_views;
create policy message_media_views_insert_member
on public.message_media_views for insert to authenticated
with check (
  viewer_user_id = (select auth.uid())
  and exists (
    select 1
    from public.messages m
    join public.conversation_members cm on cm.conversation_id = m.conversation_id
    where m.id = message_id and cm.user_id = (select auth.uid())
  )
);

create index if not exists messages_reply_to_message_id_idx
  on public.messages(reply_to_message_id);
