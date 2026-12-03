-- Applied to Supabase project wjnhtxzdcsflbnvaihmt as migration
-- expand_media_calls_events_safety_and_assistant.
-- This file mirrors the additive schema extension; never reset the live database
-- to replay it without first checking the Supabase migration ledger.

create table if not exists public.media_assets (
 id uuid primary key default gen_random_uuid(), owner_user_id uuid not null references auth.users(id) on delete cascade,
 storage_path text not null unique, media_type text not null check(media_type in ('image','video','audio','document')),
 mime_type text, byte_size bigint check(byte_size is null or byte_size>=0),
 duration_seconds integer check(duration_seconds is null or duration_seconds>=0),
 visibility text not null default 'private' check(visibility in ('public','followers','private')), created_at timestamptz not null default now()
);
create index if not exists media_assets_owner_created_idx on public.media_assets(owner_user_id,created_at desc);

create table if not exists public.video_channels (
 id uuid primary key default gen_random_uuid(), owner_user_id uuid not null references auth.users(id) on delete cascade,
 name text not null check(char_length(name) between 2 and 80), description text not null default '', avatar_path text,
 visibility text not null default 'public' check(visibility in ('public','private')), created_at timestamptz not null default now()
);
create index if not exists video_channels_owner_idx on public.video_channels(owner_user_id);

create table if not exists public.video_playlists (
 id uuid primary key default gen_random_uuid(), owner_user_id uuid not null references auth.users(id) on delete cascade,
 channel_id uuid references public.video_channels(id) on delete set null, title text not null check(char_length(title) between 1 and 120),
 description text not null default '', visibility text not null default 'public' check(visibility in ('public','private')), created_at timestamptz not null default now()
);
create index if not exists video_playlists_owner_idx on public.video_playlists(owner_user_id);

create table if not exists public.video_library_items (
 id uuid primary key default gen_random_uuid(), owner_user_id uuid not null references auth.users(id) on delete cascade,
 media_asset_id uuid not null references public.media_assets(id) on delete cascade,
 channel_id uuid references public.video_channels(id) on delete set null,
 playlist_id uuid references public.video_playlists(id) on delete set null,
 title text not null check(char_length(title) between 1 and 180), description text not null default '',
 status text not null default 'processing' check(status in ('processing','ready','failed','removed')),
 visibility text not null default 'public' check(visibility in ('public','followers','private')), created_at timestamptz not null default now()
);
create index if not exists video_library_public_idx on public.video_library_items(status,visibility,created_at desc);
create index if not exists video_library_owner_idx on public.video_library_items(owner_user_id,created_at desc);

create table if not exists public.video_views (
 video_id uuid not null references public.video_library_items(id) on delete cascade,
 viewer_user_id uuid not null references auth.users(id) on delete cascade,
 watched_seconds integer not null default 0 check(watched_seconds>=0),
 last_position_seconds integer not null default 0 check(last_position_seconds>=0),
 updated_at timestamptz not null default now(), primary key(video_id,viewer_user_id)
);
create table if not exists public.live_sessions (
 id uuid primary key default gen_random_uuid(), host_user_id uuid not null references auth.users(id) on delete cascade,
 channel_id uuid references public.video_channels(id) on delete set null,
 title text not null check(char_length(title) between 1 and 160),
 status text not null default 'scheduled' check(status in ('scheduled','live','ended','cancelled')),
 scheduled_at timestamptz, started_at timestamptz, ended_at timestamptz, created_at timestamptz not null default now()
);
create index if not exists live_sessions_status_idx on public.live_sessions(status,scheduled_at);

create table if not exists public.call_sessions (
 id uuid primary key default gen_random_uuid(), created_by uuid not null references auth.users(id) on delete cascade,
 conversation_id uuid references public.conversations(id) on delete set null,
 call_type text not null check(call_type in ('voice','video','meeting')),
 status text not null default 'ringing' check(status in ('ringing','active','ended','missed','declined')),
 started_at timestamptz, ended_at timestamptz, created_at timestamptz not null default now()
);
create table if not exists public.call_participants (
 call_id uuid not null references public.call_sessions(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, joined_at timestamptz, left_at timestamptz,
 primary key(call_id,user_id)
);
create index if not exists call_participants_user_idx on public.call_participants(user_id,call_id);

create table if not exists public.events (
 id uuid primary key default gen_random_uuid(), owner_user_id uuid not null references auth.users(id) on delete cascade,
 title text not null check(char_length(title) between 2 and 160), description text not null default '',
 starts_at timestamptz not null, ends_at timestamptz,
 visibility text not null default 'public' check(visibility in ('public','private')),
 created_at timestamptz not null default now(), check(ends_at is null or ends_at>starts_at)
);
create index if not exists events_starts_idx on public.events(starts_at);
create table if not exists public.event_attendees (
 event_id uuid not null references public.events(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 attendance_status text not null default 'going' check(attendance_status in ('going','interested','not_going')),
 created_at timestamptz not null default now(), primary key(event_id,user_id)
);

create table if not exists public.content_reports (
 id uuid primary key default gen_random_uuid(), reporter_user_id uuid not null references auth.users(id) on delete cascade,
 target_type text not null check(target_type in ('user','post','comment','message','circle','page','video')),
 target_id uuid not null, reason text not null check(char_length(reason) between 3 and 100),
 details text not null default '', status text not null default 'open' check(status in ('open','reviewing','resolved','dismissed')),
 created_at timestamptz not null default now()
);
create index if not exists content_reports_status_idx on public.content_reports(status,created_at);
create table if not exists public.user_devices (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 device_label text not null default 'Device', platform text not null check(platform in ('android','ios','web','other')),
 push_token text, last_seen_at timestamptz not null default now(), revoked_at timestamptz, created_at timestamptz not null default now()
);
create index if not exists user_devices_user_idx on public.user_devices(user_id,last_seen_at desc);

create table if not exists public.assistant_preferences (
 user_id uuid primary key references auth.users(id) on delete cascade,
 assistant_enabled boolean not null default true, voice_enabled boolean not null default false,
 floating_enabled boolean not null default true,
 allowed_permissions text[] not null default array['general','drafting','navigation']::text[],
 updated_at timestamptz not null default now(),
 constraint assistant_no_wallet_access check(not ('wallet'=any(allowed_permissions)))
);

alter table public.media_assets enable row level security;
alter table public.video_channels enable row level security;
alter table public.video_playlists enable row level security;
alter table public.video_library_items enable row level security;
alter table public.video_views enable row level security;
alter table public.live_sessions enable row level security;
alter table public.call_sessions enable row level security;
alter table public.call_participants enable row level security;
alter table public.events enable row level security;
alter table public.event_attendees enable row level security;
alter table public.content_reports enable row level security;
alter table public.user_devices enable row level security;
alter table public.assistant_preferences enable row level security;

create policy media_owner_all on public.media_assets for all to authenticated using(owner_user_id=auth.uid()) with check(owner_user_id=auth.uid());
create policy channels_public_or_owner_select on public.video_channels for select to authenticated using(visibility='public' or owner_user_id=auth.uid());
create policy channels_owner_manage on public.video_channels for all to authenticated using(owner_user_id=auth.uid()) with check(owner_user_id=auth.uid());
create policy playlists_public_or_owner_select on public.video_playlists for select to authenticated using(visibility='public' or owner_user_id=auth.uid());
create policy playlists_owner_manage on public.video_playlists for all to authenticated using(owner_user_id=auth.uid()) with check(owner_user_id=auth.uid());
create policy videos_visible_select on public.video_library_items for select to authenticated using(status='ready' and (visibility='public' or owner_user_id=auth.uid()));
create policy videos_owner_manage on public.video_library_items for all to authenticated using(owner_user_id=auth.uid()) with check(owner_user_id=auth.uid());
create policy video_views_owner_all on public.video_views for all to authenticated using(viewer_user_id=auth.uid()) with check(viewer_user_id=auth.uid());
create policy live_public_or_host_select on public.live_sessions for select to authenticated using(status='live' or host_user_id=auth.uid());
create policy live_host_manage on public.live_sessions for all to authenticated using(host_user_id=auth.uid()) with check(host_user_id=auth.uid());
create policy calls_participant_select on public.call_sessions for select to authenticated using(created_by=auth.uid() or exists(select 1 from public.call_participants cp where cp.call_id=id and cp.user_id=auth.uid()));
create policy calls_creator_insert on public.call_sessions for insert to authenticated with check(created_by=auth.uid());
create policy calls_creator_update on public.call_sessions for update to authenticated using(created_by=auth.uid()) with check(created_by=auth.uid());
create policy call_participants_self_select on public.call_participants for select to authenticated using(user_id=auth.uid());
create policy call_participants_self_insert on public.call_participants for insert to authenticated with check(user_id=auth.uid());
create policy call_participants_self_update on public.call_participants for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy events_public_or_owner_select on public.events for select to authenticated using(visibility='public' or owner_user_id=auth.uid());
create policy events_owner_manage on public.events for all to authenticated using(owner_user_id=auth.uid()) with check(owner_user_id=auth.uid());
create policy event_attendees_self_select on public.event_attendees for select to authenticated using(user_id=auth.uid());
create policy event_attendees_self_insert on public.event_attendees for insert to authenticated with check(user_id=auth.uid());
create policy event_attendees_self_update on public.event_attendees for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy reports_submit_self on public.content_reports for insert to authenticated with check(reporter_user_id=auth.uid());
create policy reports_read_own on public.content_reports for select to authenticated using(reporter_user_id=auth.uid());
create policy devices_self_all on public.user_devices for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy assistant_preferences_self_all on public.assistant_preferences for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());

create index if not exists circle_members_user_idx on public.circle_members(user_id);
create index if not exists circle_posts_circle_idx on public.circle_posts(circle_id,created_at desc);
create index if not exists circle_posts_author_idx on public.circle_posts(author_user_id);
create index if not exists circles_owner_idx on public.circles(owner_user_id);
create index if not exists conversations_creator_idx on public.conversations(created_by);
create index if not exists messages_sender_idx on public.messages(sender_user_id);
create index if not exists notifications_actor_idx on public.notifications(actor_user_id);
create index if not exists page_members_user_idx on public.page_members(user_id);
create index if not exists post_comments_author_idx on public.post_comments(author_user_id);
create index if not exists post_reactions_user_idx on public.post_reactions(user_id);
create index if not exists posts_identity_idx on public.posts(identity_id);
create index if not exists saved_posts_post_idx on public.saved_posts(post_id);
create index if not exists story_views_viewer_idx on public.story_views(viewer_user_id);
create index if not exists user_blocks_blocked_idx on public.user_blocks(blocked_user_id);
