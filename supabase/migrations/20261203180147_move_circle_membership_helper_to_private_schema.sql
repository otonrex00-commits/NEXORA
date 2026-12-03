create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;
create or replace function private.is_circle_member(target_circle_id uuid)
returns boolean language sql stable security definer set search_path=public
as $$
 select exists(select 1 from public.circle_members cm where cm.circle_id=target_circle_id and cm.user_id=auth.uid());
$$;
revoke all on function private.is_circle_member(uuid) from public;
revoke all on function private.is_circle_member(uuid) from anon;
grant execute on function private.is_circle_member(uuid) to authenticated;
drop policy if exists circles_public_or_member_select on public.circles;
create policy circles_public_or_member_select on public.circles for select to authenticated
using (visibility='public' or owner_user_id=auth.uid() or private.is_circle_member(id));
drop policy if exists circle_members_select_visible_to_members on public.circle_members;
create policy circle_members_select_visible_to_members on public.circle_members for select to authenticated
using (user_id=auth.uid() or private.is_circle_member(circle_id));
drop function if exists public.is_circle_member(uuid);
