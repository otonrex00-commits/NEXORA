-- Apply block rules to public content and honor follower-only video visibility.
drop policy if exists profiles_public_select on public.profiles;
create policy profiles_public_select
on public.profiles
for select
to authenticated
using (not private.nexora_pair_is_blocked(auth.uid(), id));

drop policy if exists posts_public_or_own_select on public.posts;
create policy posts_public_or_own_select
on public.posts
for select
to authenticated
using (
  author_user_id = auth.uid()
  or (
    not private.nexora_pair_is_blocked(auth.uid(), author_user_id)
    and (
      (
        visibility = 'public'
        and (
          coalesce(
            (select p.account_private from public.profiles p where p.id = posts.author_user_id),
            false
          ) = false
          or exists (
            select 1 from public.follows f
            where f.follower_user_id = auth.uid()
              and f.followed_user_id = posts.author_user_id
          )
        )
      )
      or (
        visibility = 'followers'
        and exists (
          select 1 from public.follows f
          where f.follower_user_id = auth.uid()
            and f.followed_user_id = posts.author_user_id
        )
      )
    )
  )
);

drop policy if exists stories_select_authenticated on public.stories;
create policy stories_select_authenticated
on public.stories
for select
to authenticated
using (
  expires_at > now()
  and (
    author_user_id = auth.uid()
    or (
      not private.nexora_pair_is_blocked(auth.uid(), author_user_id)
      and (
        coalesce(
          (select p.account_private from public.profiles p where p.id = stories.author_user_id),
          false
        ) = false
        or exists (
          select 1 from public.follows f
          where f.follower_user_id = auth.uid()
            and f.followed_user_id = stories.author_user_id
        )
      )
    )
  )
);

drop policy if exists story_highlights_read_authenticated on public.story_highlights;
create policy story_highlights_read_authenticated
on public.story_highlights
for select
to authenticated
using (
  owner_user_id = auth.uid()
  or (
    not private.nexora_pair_is_blocked(auth.uid(), owner_user_id)
    and (
      coalesce(
        (select p.account_private from public.profiles p where p.id = story_highlights.owner_user_id),
        false
      ) = false
      or exists (
        select 1 from public.follows f
        where f.follower_user_id = auth.uid()
          and f.followed_user_id = story_highlights.owner_user_id
      )
    )
  )
);

drop policy if exists videos_visible_select on public.video_library_items;
create policy videos_visible_select
on public.video_library_items
for select
to authenticated
using (
  owner_user_id = auth.uid()
  or (
    status = 'ready'
    and not private.nexora_pair_is_blocked(auth.uid(), owner_user_id)
    and (
      (
        visibility in ('public', 'unlisted')
        and (
          coalesce(
            (select p.account_private from public.profiles p where p.id = video_library_items.owner_user_id),
            false
          ) = false
          or exists (
            select 1 from public.follows f
            where f.follower_user_id = auth.uid()
              and f.followed_user_id = video_library_items.owner_user_id
          )
        )
      )
      or (
        visibility = 'followers'
        and exists (
          select 1 from public.follows f
          where f.follower_user_id = auth.uid()
            and f.followed_user_id = video_library_items.owner_user_id
        )
      )
    )
  )
);

alter table public.short_video_items
  drop constraint if exists short_video_items_visibility_check;
alter table public.short_video_items
  add constraint short_video_items_visibility_check
  check (visibility = any (array['public'::text, 'unlisted'::text, 'followers'::text, 'private'::text]));

drop policy if exists short_video_public_or_owner_read on public.short_video_items;
create policy short_video_public_or_owner_read
on public.short_video_items
for select
to authenticated
using (
  owner_user_id = auth.uid()
  or (
    status = 'ready'
    and not private.nexora_pair_is_blocked(auth.uid(), owner_user_id)
    and (
      (
        visibility in ('public', 'unlisted')
        and (
          coalesce(
            (select p.account_private from public.profiles p where p.id = short_video_items.owner_user_id),
            false
          ) = false
          or exists (
            select 1 from public.follows f
            where f.follower_user_id = auth.uid()
              and f.followed_user_id = short_video_items.owner_user_id
          )
        )
      )
      or (
        visibility = 'followers'
        and exists (
          select 1 from public.follows f
          where f.follower_user_id = auth.uid()
            and f.followed_user_id = short_video_items.owner_user_id
        )
      )
    )
  )
);

drop policy if exists media_public_ready_video_select on public.media_assets;
create policy media_public_ready_video_select
on public.media_assets
for select
to authenticated
using (
  exists (
    select 1 from public.video_library_items v
    where v.media_asset_id = media_assets.id and v.status = 'ready'
  )
  or exists (
    select 1 from public.short_video_items s
    where s.media_asset_id = media_assets.id and s.status = 'ready'
  )
);

drop policy if exists nexora_media_public_ready_video_select on storage.objects;
create policy nexora_media_public_ready_video_select
on storage.objects
for select
to authenticated
using (
  bucket_id = 'nexora-media'
  and exists (
    select 1
    from public.media_assets a
    where a.storage_path = objects.name
      and (
        exists (
          select 1 from public.video_library_items v
          where v.media_asset_id = a.id and v.status = 'ready'
        )
        or exists (
          select 1 from public.short_video_items s
          where s.media_asset_id = a.id and s.status = 'ready'
        )
      )
  )
);
