-- NEXORA engagement, privacy, profile customization and story highlights
alter table public.user_preferences
  add column if not exists profile_theme text not null default 'classic',
  add column if not exists profile_cover_path text,
  add column if not exists pinned_post_ids uuid[] not null default '{}',
  add column if not exists feed_preference text not null default 'for_you',
  add column if not exists account_private boolean not null default false,
  add column if not exists allow_message_requests boolean not null default true,
  add column if not exists show_online_status boolean not null default true,
  add column if not exists read_receipts_enabled boolean not null default true;

alter table public.user_preferences
  drop constraint if exists user_preferences_profile_theme_check,
  add constraint user_preferences_profile_theme_check
    check (profile_theme in ('classic','silver','midnight','violet')),
  drop constraint if exists user_preferences_feed_preference_check,
  add constraint user_preferences_feed_preference_check
    check (feed_preference in ('for_you','following','latest'));

create table if not exists public.blocked_users (
  blocker_user_id uuid not null references auth.users(id) on delete cascade,
  blocked_user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_user_id, blocked_user_id),
  constraint blocked_users_no_self_block check (blocker_user_id <> blocked_user_id)
);
alter table public.blocked_users enable row level security;
drop policy if exists blocked_users_own on public.blocked_users;
create policy blocked_users_own on public.blocked_users
  for all to authenticated
  using (blocker_user_id = auth.uid())
  with check (blocker_user_id = auth.uid());

create table if not exists public.story_highlights (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 32),
  cover_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists story_highlights_owner_created_idx
  on public.story_highlights(owner_user_id, created_at desc);
alter table public.story_highlights enable row level security;
drop policy if exists story_highlights_read_authenticated on public.story_highlights;
create policy story_highlights_read_authenticated on public.story_highlights
  for select to authenticated using (true);
drop policy if exists story_highlights_owner_manage on public.story_highlights;
create policy story_highlights_owner_manage on public.story_highlights
  for all to authenticated
  using (owner_user_id = auth.uid())
  with check (owner_user_id = auth.uid());

create table if not exists public.story_highlight_items (
  id uuid primary key default gen_random_uuid(),
  highlight_id uuid not null references public.story_highlights(id) on delete cascade,
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  media_path text not null,
  caption text not null default '',
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);
create index if not exists story_highlight_items_order_idx
  on public.story_highlight_items(highlight_id, sort_order, created_at);
alter table public.story_highlight_items enable row level security;
drop policy if exists story_highlight_items_read_authenticated on public.story_highlight_items;
create policy story_highlight_items_read_authenticated on public.story_highlight_items
  for select to authenticated using (true);
drop policy if exists story_highlight_items_owner_manage on public.story_highlight_items;
create policy story_highlight_items_owner_manage on public.story_highlight_items
  for all to authenticated
  using (owner_user_id = auth.uid())
  with check (
    owner_user_id = auth.uid()
    and exists (
      select 1 from public.story_highlights h
      where h.id = highlight_id and h.owner_user_id = auth.uid()
    )
  );

create or replace function public.notify_new_follow()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.follower_user_id <> new.followed_user_id then
    insert into public.notifications(recipient_user_id, actor_user_id, notification_type, entity_id, title, body)
    values (new.followed_user_id, new.follower_user_id, 'follow', new.follower_user_id,
      'New follower', 'Someone started following you.');
  end if;
  return new;
end;
$$;
drop trigger if exists follows_notify_new_follow on public.follows;
create trigger follows_notify_new_follow after insert on public.follows
for each row execute function public.notify_new_follow();

create or replace function public.notify_post_comment()
returns trigger language plpgsql security definer set search_path = public as $$
declare post_owner uuid;
begin
  select author_user_id into post_owner from public.posts where id = new.post_id;
  if post_owner is not null and post_owner <> new.author_user_id then
    insert into public.notifications(recipient_user_id, actor_user_id, notification_type, entity_id, title, body)
    values (post_owner, new.author_user_id, 'comment', new.post_id,
      'New comment', 'Someone commented on your post.');
  end if;
  return new;
end;
$$;
drop trigger if exists post_comments_notify_owner on public.post_comments;
create trigger post_comments_notify_owner after insert on public.post_comments
for each row execute function public.notify_post_comment();

create or replace function public.notify_post_reaction()
returns trigger language plpgsql security definer set search_path = public as $$
declare post_owner uuid;
begin
  select author_user_id into post_owner from public.posts where id = new.post_id;
  if post_owner is not null and post_owner <> new.user_id then
    insert into public.notifications(recipient_user_id, actor_user_id, notification_type, entity_id, title, body)
    values (post_owner, new.user_id, 'reaction', new.post_id,
      'New reaction', 'Someone reacted to your post.');
  end if;
  return new;
end;
$$;
drop trigger if exists post_reactions_notify_owner on public.post_reactions;
create trigger post_reactions_notify_owner after insert on public.post_reactions
for each row execute function public.notify_post_reaction();
