-- media_assets: separate owner writes and merge equivalent read paths.
drop policy if exists media_owner_all on public.media_assets;
drop policy if exists media_admin_read on public.media_assets;
drop policy if exists media_public_ready_video_select on public.media_assets;
create policy media_owner_insert on public.media_assets for insert to authenticated
with check (owner_user_id = (select auth.uid()));
create policy media_owner_update on public.media_assets for update to authenticated
using (owner_user_id = (select auth.uid()))
with check (owner_user_id = (select auth.uid()));
create policy media_owner_delete on public.media_assets for delete to authenticated
using (owner_user_id = (select auth.uid()));
create policy media_access_select on public.media_assets for select to authenticated
using (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin'
  or owner_user_id = (select auth.uid())
  or exists (
    select 1 from public.video_library_items v
    where v.media_asset_id = media_assets.id and v.status = 'ready'
  )
  or exists (
    select 1 from public.short_video_items s
    where s.media_asset_id = media_assets.id and s.status = 'ready'
  )
);

-- Short videos: one SELECT policy and one combined owner/admin UPDATE policy.
drop policy if exists short_video_owner_manage on public.short_video_items;
drop policy if exists short_video_admin_read on public.short_video_items;
drop policy if exists short_video_admin_update on public.short_video_items;
drop policy if exists short_video_public_or_owner_read on public.short_video_items;
create policy short_video_owner_insert on public.short_video_items for insert to authenticated
with check (owner_user_id = (select auth.uid()));
create policy short_video_owner_delete on public.short_video_items for delete to authenticated
using (owner_user_id = (select auth.uid()));
create policy short_video_owner_or_admin_update on public.short_video_items for update to authenticated
using (
  owner_user_id = (select auth.uid())
  or ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin'
)
with check (
  owner_user_id = (select auth.uid())
  or (
    ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin'
    and status = any (array['ready'::text,'rejected'::text,'removed'::text])
  )
);
create policy short_video_access_select on public.short_video_items for select to authenticated
using (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin'
  or owner_user_id = (select auth.uid())
  or (
    status = 'ready'
    and not private.nexora_pair_is_blocked((select auth.uid()), owner_user_id)
    and (
      (
        visibility = any (array['public'::text,'unlisted'::text])
        and (
          coalesce((select p.account_private from public.profiles p where p.id = short_video_items.owner_user_id), false) = false
          or exists (
            select 1 from public.follows f
            where f.follower_user_id = (select auth.uid())
              and f.followed_user_id = short_video_items.owner_user_id
          )
        )
      )
      or (
        visibility = 'followers'
        and exists (
          select 1 from public.follows f
          where f.follower_user_id = (select auth.uid())
            and f.followed_user_id = short_video_items.owner_user_id
        )
      )
    )
  )
);

-- Full videos: same owner/admin split, preserving admin moderation statuses.
drop policy if exists videos_owner_manage on public.video_library_items;
drop policy if exists full_video_admin_read on public.video_library_items;
drop policy if exists full_video_admin_update on public.video_library_items;
drop policy if exists videos_visible_select on public.video_library_items;
create policy videos_owner_insert on public.video_library_items for insert to authenticated
with check (owner_user_id = (select auth.uid()));
create policy videos_owner_delete on public.video_library_items for delete to authenticated
using (owner_user_id = (select auth.uid()));
create policy videos_owner_or_admin_update on public.video_library_items for update to authenticated
using (
  owner_user_id = (select auth.uid())
  or ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin'
)
with check (
  owner_user_id = (select auth.uid())
  or (
    ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin'
    and status = any (array['ready'::text,'failed'::text,'removed'::text])
  )
);
create policy videos_access_select on public.video_library_items for select to authenticated
using (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin'
  or owner_user_id = (select auth.uid())
  or (
    status = 'ready'
    and not private.nexora_pair_is_blocked((select auth.uid()), owner_user_id)
    and (
      (
        visibility = any (array['public'::text,'unlisted'::text])
        and (
          coalesce((select p.account_private from public.profiles p where p.id = video_library_items.owner_user_id), false) = false
          or exists (
            select 1 from public.follows f
            where f.follower_user_id = (select auth.uid())
              and f.followed_user_id = video_library_items.owner_user_id
          )
        )
      )
      or (
        visibility = 'followers'
        and exists (
          select 1 from public.follows f
          where f.follower_user_id = (select auth.uid())
            and f.followed_user_id = video_library_items.owner_user_id
        )
      )
    )
  )
);
