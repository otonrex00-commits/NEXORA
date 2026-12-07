-- Online presence is opt-in and visible only to people the member follows
-- or to an existing direct-conversation partner.
create table if not exists public.user_presence (
  user_id uuid primary key references auth.users(id) on delete cascade,
  last_seen_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.user_presence enable row level security;
revoke all on public.user_presence from anon;
grant select, insert, update, delete on public.user_presence to authenticated;

create or replace function private.can_view_user_presence(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null
    and p_user_id is not null
    and coalesce((
      select up.show_online_status
      from public.user_preferences up
      where up.user_id = p_user_id
    ), true)
    and (
      exists (
        select 1 from public.follows f
        where f.follower_user_id = auth.uid()
          and f.followed_user_id = p_user_id
      )
      or exists (
        select 1
        from public.conversation_members mine
        join public.conversation_members other
          on other.conversation_id = mine.conversation_id
        join public.conversations c
          on c.id = mine.conversation_id
        where mine.user_id = auth.uid()
          and other.user_id = p_user_id
          and c.conversation_type = 'direct'
      )
    );
$$;
revoke all on function private.can_view_user_presence(uuid) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.can_view_user_presence(uuid) to authenticated;

drop policy if exists user_presence_visible_to_connections on public.user_presence;
create policy user_presence_visible_to_connections on public.user_presence
for select to authenticated
using (user_id = (select auth.uid()) or private.can_view_user_presence(user_id));

drop policy if exists user_presence_insert_self on public.user_presence;
create policy user_presence_insert_self on public.user_presence
for insert to authenticated
with check (user_id = (select auth.uid()));

drop policy if exists user_presence_update_self on public.user_presence;
create policy user_presence_update_self on public.user_presence
for update to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

drop policy if exists user_presence_delete_self on public.user_presence;
create policy user_presence_delete_self on public.user_presence
for delete to authenticated
using (user_id = (select auth.uid()));
