-- NEXORA role-scoped administration, restriction lockout and appeals
create or replace function private.has_platform_role(allowed_roles text[])
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.platform_admins a
    where a.user_id = (select auth.uid())
      and a.is_active = true
      and a.role = any(allowed_roles)
  );
$$;
revoke all on function private.has_platform_role(text[]) from public;
grant execute on function private.has_platform_role(text[]) to authenticated;

-- Keep each operational role inside its responsibility boundary.
drop policy if exists reports_admin_read on public.content_reports;
drop policy if exists reports_admin_update on public.content_reports;
create policy reports_moderation_read on public.content_reports
  for select to authenticated
  using (private.has_platform_role(array['owner','admin','moderator']));
create policy reports_moderation_update on public.content_reports
  for update to authenticated
  using (private.has_platform_role(array['owner','admin','moderator']))
  with check (private.has_platform_role(array['owner','admin','moderator']));

drop policy if exists support_tickets_admin_read on public.support_tickets;
drop policy if exists support_tickets_admin_update on public.support_tickets;
create policy support_tickets_staff_read on public.support_tickets
  for select to authenticated
  using (private.has_platform_role(array['owner','admin','support']));
create policy support_tickets_staff_update on public.support_tickets
  for update to authenticated
  using (private.has_platform_role(array['owner','admin','support']))
  with check (private.has_platform_role(array['owner','admin','support']));

drop policy if exists user_restrictions_admin_read on public.user_restrictions;
drop policy if exists user_restrictions_admin_insert on public.user_restrictions;
drop policy if exists user_restrictions_admin_update on public.user_restrictions;
create policy user_restrictions_moderation_read on public.user_restrictions
  for select to authenticated
  using (private.has_platform_role(array['owner','admin','moderator']) or user_id = (select auth.uid()));
create policy user_restrictions_moderation_insert on public.user_restrictions
  for insert to authenticated
  with check (
    private.has_platform_role(array['owner','admin','moderator'])
    and created_by = (select auth.uid())
  );
create policy user_restrictions_moderation_update on public.user_restrictions
  for update to authenticated
  using (private.has_platform_role(array['owner','admin','moderator']))
  with check (private.has_platform_role(array['owner','admin','moderator']));

drop policy if exists moderation_actions_admin_read on public.moderation_actions;
drop policy if exists moderation_actions_admin_insert on public.moderation_actions;
create policy moderation_actions_moderation_read on public.moderation_actions
  for select to authenticated
  using (private.has_platform_role(array['owner','admin','moderator']));
create policy moderation_actions_moderation_insert on public.moderation_actions
  for insert to authenticated
  with check (
    private.has_platform_role(array['owner','admin','moderator'])
    and admin_user_id = (select auth.uid())
  );

drop policy if exists admin_audit_logs_admin_read on public.admin_audit_logs;
drop policy if exists admin_audit_logs_admin_insert on public.admin_audit_logs;
create policy admin_audit_logs_read on public.admin_audit_logs
  for select to authenticated
  using (private.has_platform_role(array['owner','admin']));
create policy admin_audit_logs_insert on public.admin_audit_logs
  for insert to authenticated
  with check (
    private.has_platform_role(array['owner','admin','moderator','support'])
    and admin_user_id = (select auth.uid())
  );

-- Column grants prevent staff from rewriting ticket ownership or moderation history.
revoke update on public.support_tickets from authenticated;
grant update (status, assigned_admin_id, admin_response, updated_at)
  on public.support_tickets to authenticated;
revoke update on public.user_restrictions from authenticated;
grant update (revoked_at) on public.user_restrictions to authenticated;
revoke update on public.content_reports from authenticated;
grant update (status) on public.content_reports to authenticated;

-- A suspension appeal remains available even while the rest of the app is locked.
create table if not exists public.restriction_appeals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  restriction_id uuid not null references public.user_restrictions(id) on delete cascade,
  explanation text not null check (char_length(explanation) between 10 and 3000),
  status text not null default 'open' check (status in ('open','reviewing','approved','denied')),
  admin_response text,
  reviewed_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  unique (user_id, restriction_id)
);
create index if not exists restriction_appeals_status_created
  on public.restriction_appeals(status, created_at desc);
alter table public.restriction_appeals enable row level security;
grant select, insert, update on public.restriction_appeals to authenticated;
create policy restriction_appeals_read_self on public.restriction_appeals
  for select to authenticated using (user_id = (select auth.uid()));
create policy restriction_appeals_submit_self on public.restriction_appeals
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy restriction_appeals_moderation_read on public.restriction_appeals
  for select to authenticated using (private.has_platform_role(array['owner','admin','moderator']));
create policy restriction_appeals_moderation_update on public.restriction_appeals
  for update to authenticated
  using (private.has_platform_role(array['owner','admin','moderator']))
  with check (
    private.has_platform_role(array['owner','admin','moderator'])
    and reviewed_by = (select auth.uid())
  );

-- Enforce suspension on database access, not just the client-side auth gate.
create or replace function private.current_user_is_suspended()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.user_restrictions r
    where r.user_id = (select auth.uid())
      and r.restriction_type = 'suspended'
      and r.revoked_at is null
      and r.starts_at <= now()
      and (r.ends_at is null or r.ends_at > now())
  );
$$;
revoke all on function private.current_user_is_suspended() from public;
grant execute on function private.current_user_is_suspended() to authenticated;

do $$
declare t record;
begin
  for t in
    select c.relname
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'r'
      and c.relrowsecurity
      and c.relname not in (
        'platform_admins',
        'user_restrictions',
        'support_tickets',
        'restriction_appeals',
        'content_reports',
        'wallet_accounts',
        'wallet_transactions'
      )
  loop
    execute format('drop policy if exists suspension_lockout on public.%I', t.relname);
    execute format(
      'create policy suspension_lockout on public.%I as restrictive for all to authenticated using (not private.current_user_is_suspended()) with check (not private.current_user_is_suspended())',
      t.relname
    );
  end loop;
end;
$$;
