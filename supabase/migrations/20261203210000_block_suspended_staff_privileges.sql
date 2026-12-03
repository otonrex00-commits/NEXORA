-- Suspended accounts must not retain privileged staff access.
create or replace function private.has_platform_role(allowed_roles text[])
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.platform_admins a
    where a.user_id = (select auth.uid())
      and a.is_active = true
      and a.role = any(allowed_roles)
  ) and not private.current_user_is_suspended();
$$;

create or replace function private.is_platform_admin()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.platform_admins a
    where a.user_id = (select auth.uid()) and a.is_active = true
  ) and not private.current_user_is_suspended();
$$;
revoke all on function private.has_platform_role(text[]) from public;
revoke all on function private.is_platform_admin() from public;
grant execute on function private.has_platform_role(text[]) to authenticated;
grant execute on function private.is_platform_admin() to authenticated;
