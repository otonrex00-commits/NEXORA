-- Allow creators to pin either a post or a video, and save Shorts/full videos to Favorites.
alter table public.profiles
  add column if not exists pinned_content_ids uuid[] not null default '{}';

create table if not exists public.saved_video_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  video_kind text not null check (video_kind in ('short','full')),
  video_id uuid not null,
  created_at timestamptz not null default now(),
  unique (user_id, video_kind, video_id)
);
create index if not exists saved_video_items_user_created_idx
  on public.saved_video_items(user_id, created_at desc);

alter table public.saved_video_items enable row level security;
revoke all on public.saved_video_items from anon;
grant select, insert, delete on public.saved_video_items to authenticated;

drop policy if exists saved_video_items_owner_read on public.saved_video_items;
create policy saved_video_items_owner_read on public.saved_video_items
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists saved_video_items_owner_delete on public.saved_video_items;
create policy saved_video_items_owner_delete on public.saved_video_items
  for delete to authenticated using (user_id = (select auth.uid()));

drop policy if exists saved_video_items_visible_insert on public.saved_video_items;
create policy saved_video_items_visible_insert on public.saved_video_items
  for insert to authenticated with check (
    user_id = (select auth.uid())
    and (
      (video_kind = 'short' and exists (
        select 1 from public.short_video_items s
        where s.id = video_id and s.status = 'ready'
          and (
            s.visibility in ('public','unlisted')
            or s.owner_user_id = (select auth.uid())
            or (s.visibility = 'followers' and exists (
              select 1 from public.follows f
              where f.follower_user_id = (select auth.uid())
                and f.followed_user_id = s.owner_user_id
            ))
          )
      ))
      or
      (video_kind = 'full' and exists (
        select 1 from public.video_library_items v
        where v.id = video_id and v.status = 'ready'
          and (v.visibility in ('public','unlisted')
            or v.owner_user_id = (select auth.uid())
            or (v.visibility = 'followers' and exists (
              select 1 from public.follows f
              where f.follower_user_id = (select auth.uid())
                and f.followed_user_id = v.owner_user_id
            )))
      ))
    )
  );
