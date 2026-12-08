-- Consolidate playlist permissions while retaining public and owner access.
drop policy if exists playlists_owner_manage on public.video_playlists;
drop policy if exists video_playlists_owner_manage on public.video_playlists;
drop policy if exists playlists_public_or_owner_select on public.video_playlists;
drop policy if exists video_playlists_public_read on public.video_playlists;
create policy video_playlists_owner_insert on public.video_playlists for insert to authenticated
with check (owner_user_id = (select auth.uid()));
create policy video_playlists_owner_update on public.video_playlists for update to authenticated
using (owner_user_id = (select auth.uid()))
with check (owner_user_id = (select auth.uid()));
create policy video_playlists_owner_delete on public.video_playlists for delete to authenticated
using (owner_user_id = (select auth.uid()));
create policy video_playlists_access_select on public.video_playlists for select to authenticated
using (visibility = 'public' or owner_user_id = (select auth.uid()));

-- Playlist item read/write access follows the parent playlist's visibility/owner.
drop policy if exists video_playlist_items_owner_manage on public.video_playlist_items;
drop policy if exists video_playlist_items_public_read on public.video_playlist_items;
create policy video_playlist_items_owner_insert on public.video_playlist_items for insert to authenticated
with check (
  exists (
    select 1 from public.video_playlists p
    where p.id = video_playlist_items.playlist_id
      and p.owner_user_id = (select auth.uid())
  )
);
create policy video_playlist_items_owner_update on public.video_playlist_items for update to authenticated
using (
  exists (
    select 1 from public.video_playlists p
    where p.id = video_playlist_items.playlist_id
      and p.owner_user_id = (select auth.uid())
  )
)
with check (
  exists (
    select 1 from public.video_playlists p
    where p.id = video_playlist_items.playlist_id
      and p.owner_user_id = (select auth.uid())
  )
);
create policy video_playlist_items_owner_delete on public.video_playlist_items for delete to authenticated
using (
  exists (
    select 1 from public.video_playlists p
    where p.id = video_playlist_items.playlist_id
      and p.owner_user_id = (select auth.uid())
  )
);
create policy video_playlist_items_access_select on public.video_playlist_items for select to authenticated
using (
  exists (
    select 1 from public.video_playlists p
    where p.id = video_playlist_items.playlist_id
      and (p.visibility = 'public' or p.owner_user_id = (select auth.uid()))
  )
);
