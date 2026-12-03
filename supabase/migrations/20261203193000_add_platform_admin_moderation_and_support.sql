-- NEXORA platform administration, moderation, restrictions and support
create table if not exists public.platform_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','admin','moderator','support')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users(id)
);
alter table public.platform_admins enable row level security;
revoke all on public.platform_admins from anon, authenticated;
grant select on public.platform_admins to authenticated;
create policy platform_admins_read_self on public.platform_admins
  for select to authenticated using (user_id = (select auth.uid()));

create or replace function private.is_platform_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.platform_admins a
    where a.user_id = (select auth.uid()) and a.is_active = true);
$$;
revoke all on function private.is_platform_admin() from public;
grant usage on schema private to authenticated;
grant execute on function private.is_platform_admin() to authenticated;

create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  subject text not null check (char_length(subject) between 3 and 160),
  description text not null check (char_length(description) between 5 and 10000),
  category text not null default 'general' check (category in ('account','safety','payments','technical','privacy','general')),
  priority text not null default 'normal' check (priority in ('low','normal','high','urgent')),
  status text not null default 'open' check (status in ('open','in_progress','waiting_user','resolved','closed')),
  assigned_admin_id uuid references auth.users(id),
  admin_response text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.support_tickets enable row level security;
create policy support_tickets_submit_self on public.support_tickets for insert to authenticated
  with check (owner_user_id = (select auth.uid()));
create policy support_tickets_read_self on public.support_tickets for select to authenticated
  using (owner_user_id = (select auth.uid()));
create policy support_tickets_admin_read on public.support_tickets for select to authenticated
  using (private.is_platform_admin());
create policy support_tickets_admin_update on public.support_tickets for update to authenticated
  using (private.is_platform_admin()) with check (private.is_platform_admin());

create table if not exists public.user_restrictions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  restriction_type text not null check (restriction_type in ('suspended','posting','messaging','media_upload')),
  reason text not null check (char_length(reason) between 3 and 1000),
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  revoked_at timestamptz,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at)
);
create index if not exists user_restrictions_active_lookup
  on public.user_restrictions(user_id, restriction_type, starts_at, ends_at)
  where revoked_at is null;
alter table public.user_restrictions enable row level security;
create policy user_restrictions_admin_read on public.user_restrictions for select to authenticated
  using (private.is_platform_admin());
create policy user_restrictions_admin_insert on public.user_restrictions for insert to authenticated
  with check (private.is_platform_admin() and created_by = (select auth.uid()));
create policy user_restrictions_admin_update on public.user_restrictions for update to authenticated
  using (private.is_platform_admin()) with check (private.is_platform_admin());

create table if not exists public.moderation_actions (
  id uuid primary key default gen_random_uuid(),
  target_type text not null check (target_type in ('user','post','comment','message','circle','page','video')),
  target_id uuid not null,
  action text not null check (action in ('reviewed','content_removed','warning_issued','restriction_applied','restriction_revoked','report_dismissed')),
  reason text not null check (char_length(reason) between 3 and 1000),
  related_report_id uuid references public.content_reports(id) on delete set null,
  admin_user_id uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
alter table public.moderation_actions enable row level security;
create policy moderation_actions_admin_read on public.moderation_actions for select to authenticated
  using (private.is_platform_admin());
create policy moderation_actions_admin_insert on public.moderation_actions for insert to authenticated
  with check (private.is_platform_admin() and admin_user_id = (select auth.uid()));

create table if not exists public.admin_audit_logs (
  id bigint generated always as identity primary key,
  admin_user_id uuid not null references auth.users(id),
  action text not null,
  target_type text,
  target_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.admin_audit_logs enable row level security;
create policy admin_audit_logs_admin_read on public.admin_audit_logs for select to authenticated
  using (private.is_platform_admin());
create policy admin_audit_logs_admin_insert on public.admin_audit_logs for insert to authenticated
  with check (private.is_platform_admin() and admin_user_id = (select auth.uid()));

create policy reports_admin_read on public.content_reports for select to authenticated
  using (private.is_platform_admin());
create policy reports_admin_update on public.content_reports for update to authenticated
  using (private.is_platform_admin()) with check (private.is_platform_admin());

create or replace function private.enforce_user_restrictions()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare actor uuid; restriction text; blocked boolean;
begin
  actor := case tg_table_name
    when 'messages' then (to_jsonb(new)->>'sender_user_id')::uuid
    when 'media_assets' then (to_jsonb(new)->>'owner_user_id')::uuid
    when 'stories' then (to_jsonb(new)->>'author_user_id')::uuid
    when 'post_comments' then (to_jsonb(new)->>'author_user_id')::uuid
    when 'circle_posts' then (to_jsonb(new)->>'author_user_id')::uuid
    else (to_jsonb(new)->>'author_user_id')::uuid end;
  restriction := case tg_table_name when 'messages' then 'messaging'
    when 'media_assets' then 'media_upload' else 'posting' end;
  select exists (select 1 from public.user_restrictions r
    where r.user_id = actor and r.revoked_at is null and r.starts_at <= now()
      and (r.ends_at is null or r.ends_at > now())
      and r.restriction_type in ('suspended', restriction)) into blocked;
  if blocked then raise exception 'This account is currently restricted from this action.'
    using errcode = '42501'; end if;
  return new;
end;
$$;
drop trigger if exists enforce_post_restrictions on public.posts;
create trigger enforce_post_restrictions before insert on public.posts for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_comment_restrictions on public.post_comments;
create trigger enforce_comment_restrictions before insert on public.post_comments for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_message_restrictions on public.messages;
create trigger enforce_message_restrictions before insert on public.messages for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_story_restrictions on public.stories;
create trigger enforce_story_restrictions before insert on public.stories for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_circle_post_restrictions on public.circle_posts;
create trigger enforce_circle_post_restrictions before insert on public.circle_posts for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_media_asset_restrictions on public.media_assets;
create trigger enforce_media_asset_restrictions before insert on public.media_assets for each row execute function private.enforce_user_restrictions();

grant select, insert, update on public.support_tickets to authenticated;
grant select, insert, update on public.user_restrictions to authenticated;
grant select, insert on public.moderation_actions to authenticated;
grant select, insert on public.admin_audit_logs to authenticated;
