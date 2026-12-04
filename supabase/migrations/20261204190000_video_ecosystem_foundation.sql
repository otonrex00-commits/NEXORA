-- NEXORA video ecosystem foundation: Shorts, subscriptions, engagement,
-- playlists and independent creator verification scopes.
create table if not exists public.short_video_items (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  media_asset_id uuid not null references public.media_assets(id) on delete restrict,
  caption text not null default '',
  status text not null default 'processing' check (status in ('draft','processing','ready','rejected','removed')),
  visibility text not null default 'private' check (visibility in ('public','unlisted','private')),
  duration_seconds integer check (duration_seconds is null or duration_seconds between 1 and 180),
  thumbnail_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists short_video_public_feed_idx
  on public.short_video_items (created_at desc)
  where status = 'ready' and visibility = 'public';

create table if not exists public.video_channel_subscriptions (
  id uuid primary key default gen_random_uuid(),
  subscriber_user_id uuid not null references auth.users(id) on delete cascade,
  channel_id uuid not null references public.video_channels(id) on delete cascade,
  notifications_enabled boolean not null default true,
  created_at timestamptz not null default now(),
  unique (subscriber_user_id, channel_id)
);
create index if not exists video_channel_subscriptions_channel_idx
  on public.video_channel_subscriptions(channel_id);

create table if not exists public.video_engagement (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  video_kind text not null check (video_kind in ('short','full')),
  video_id uuid not null,
  reaction text not null default 'like' check (reaction in ('like','love','support','insightful')),
  created_at timestamptz not null default now(),
  unique (user_id, video_kind, video_id)
);
create index if not exists video_engagement_target_idx
  on public.video_engagement(video_kind, video_id);

create table if not exists public.video_comments (
  id uuid primary key default gen_random_uuid(),
  author_user_id uuid not null references auth.users(id) on delete cascade,
  video_kind text not null check (video_kind in ('short','full')),
  video_id uuid not null,
  parent_comment_id uuid references public.video_comments(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 5000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.video_comments
  add column if not exists video_kind text not null default 'full'
    check (video_kind in ('short','full')),
  add column if not exists parent_comment_id uuid references public.video_comments(id) on delete cascade,
  add column if not exists updated_at timestamptz not null default now();
create index if not exists video_comments_target_idx
  on public.video_comments(video_kind, video_id, created_at);

create table if not exists public.video_playlists (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 1 and 120),
  description text not null default '',
  visibility text not null default 'private' check (visibility in ('public','unlisted','private')),
  created_at timestamptz not null default now()
);
create table if not exists public.video_playlist_items (
  id uuid primary key default gen_random_uuid(),
  playlist_id uuid not null references public.video_playlists(id) on delete cascade,
  video_kind text not null check (video_kind in ('short','full')),
  video_id uuid not null,
  position integer not null default 0,
  added_at timestamptz not null default now(),
  unique (playlist_id, video_kind, video_id)
);

-- A creator can independently earn Shorts and long-form verification.
-- Only trusted server/admin workflows may transition pending requests to verified.
create table if not exists public.creator_verification_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  scope text not null check (scope in ('shorts','videos')),
  status text not null default 'pending' check (status in ('pending','verified','rejected','revoked')),
  display_name text not null,
  channel_url text,
  evidence_url text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewer_user_id uuid references auth.users(id) on delete set null,
  review_note text,
  unique (user_id, scope)
);
create index if not exists creator_verification_public_idx
  on public.creator_verification_requests(user_id, scope)
  where status = 'verified';

alter table public.short_video_items enable row level security;
alter table public.video_channel_subscriptions enable row level security;
alter table public.video_engagement enable row level security;
alter table public.video_comments enable row level security;
alter table public.video_playlists enable row level security;
alter table public.video_playlist_items enable row level security;
alter table public.creator_verification_requests enable row level security;

drop policy if exists short_video_owner_manage on public.short_video_items;
create policy short_video_owner_manage on public.short_video_items
  for all to authenticated
  using (owner_user_id = (select auth.uid()))
  with check (owner_user_id = (select auth.uid()));
drop policy if exists short_video_public_or_owner_read on public.short_video_items;
create policy short_video_public_or_owner_read on public.short_video_items
  for select to authenticated
  using ((status = 'ready' and visibility in ('public','unlisted')) or owner_user_id = (select auth.uid()));

drop policy if exists video_subscriptions_read on public.video_channel_subscriptions;
create policy video_subscriptions_read on public.video_channel_subscriptions
  for select to authenticated
  using (
    subscriber_user_id = (select auth.uid())
    or exists (select 1 from public.video_channels c where c.id = channel_id and c.owner_user_id = (select auth.uid()))
  );
drop policy if exists video_subscriptions_insert on public.video_channel_subscriptions;
create policy video_subscriptions_insert on public.video_channel_subscriptions
  for insert to authenticated
  with check (
    subscriber_user_id = (select auth.uid())
    and exists (select 1 from public.video_channels c where c.id = channel_id and c.visibility = 'public' and c.owner_user_id <> (select auth.uid()))
  );
drop policy if exists video_subscriptions_delete on public.video_channel_subscriptions;
create policy video_subscriptions_delete on public.video_channel_subscriptions
  for delete to authenticated
  using (subscriber_user_id = (select auth.uid()));

drop policy if exists video_engagement_read on public.video_engagement;
create policy video_engagement_read on public.video_engagement
  for select to authenticated using (
    exists (select 1 from public.short_video_items s where s.id = video_id and s.status = 'ready' and s.visibility in ('public','unlisted'))
    or exists (select 1 from public.video_library_items v where v.id = video_id and v.status = 'ready' and v.visibility in ('public','unlisted'))
    or user_id = (select auth.uid())
  );
drop policy if exists video_engagement_owner_write on public.video_engagement;
create policy video_engagement_owner_write on public.video_engagement
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists video_comments_read on public.video_comments;
create policy video_comments_read on public.video_comments
  for select to authenticated using (
    exists (select 1 from public.short_video_items s where s.id = video_id and s.status = 'ready' and s.visibility in ('public','unlisted'))
    or exists (select 1 from public.video_library_items v where v.id = video_id and v.status = 'ready' and v.visibility in ('public','unlisted'))
    or author_user_id = (select auth.uid())
  );
drop policy if exists video_comments_owner_write on public.video_comments;
create policy video_comments_owner_write on public.video_comments
  for all to authenticated
  using (author_user_id = (select auth.uid()))
  with check (author_user_id = (select auth.uid()));

drop policy if exists video_playlists_owner_manage on public.video_playlists;
create policy video_playlists_owner_manage on public.video_playlists
  for all to authenticated
  using (owner_user_id = (select auth.uid()))
  with check (owner_user_id = (select auth.uid()));
drop policy if exists video_playlists_public_read on public.video_playlists;
create policy video_playlists_public_read on public.video_playlists
  for select to authenticated using (visibility = 'public');

drop policy if exists video_playlist_items_owner_manage on public.video_playlist_items;
create policy video_playlist_items_owner_manage on public.video_playlist_items
  for all to authenticated
  using (exists (select 1 from public.video_playlists p where p.id = playlist_id and p.owner_user_id = (select auth.uid())))
  with check (exists (select 1 from public.video_playlists p where p.id = playlist_id and p.owner_user_id = (select auth.uid())));
drop policy if exists video_playlist_items_public_read on public.video_playlist_items;
create policy video_playlist_items_public_read on public.video_playlist_items
  for select to authenticated
  using (exists (select 1 from public.video_playlists p where p.id = playlist_id and p.visibility = 'public'));

drop policy if exists creator_verification_read on public.creator_verification_requests;
create policy creator_verification_read on public.creator_verification_requests
  for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists creator_verification_submit on public.creator_verification_requests;
create policy creator_verification_submit on public.creator_verification_requests
  for insert to authenticated
  with check (user_id = (select auth.uid()) and status = 'pending');
-- No user update/delete policy: review outcomes are reserved for trusted admin tooling.

grant select, insert, update, delete on public.short_video_items to authenticated;
grant select, insert, delete on public.video_channel_subscriptions to authenticated;
grant select, insert, update, delete on public.video_engagement to authenticated;
grant select, insert, update, delete on public.video_comments to authenticated;
grant select, insert, update, delete on public.video_playlists to authenticated;
grant select, insert, update, delete on public.video_playlist_items to authenticated;
grant select, insert on public.creator_verification_requests to authenticated;
