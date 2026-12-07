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
          select 1
          from public.video_library_items v
          where v.media_asset_id = a.id
            and v.status = 'ready'
            and (
              v.owner_user_id = (select auth.uid())
              or (
                not private.nexora_pair_is_blocked((select auth.uid()), v.owner_user_id)
                and (
                  (
                    v.visibility = any (array['public'::text, 'unlisted'::text])
                    and (
                      coalesce((select p.account_private from public.profiles p where p.id = v.owner_user_id), false) = false
                      or exists (
                        select 1 from public.follows f
                        where f.follower_user_id = (select auth.uid())
                          and f.followed_user_id = v.owner_user_id
                      )
                    )
                  )
                  or (
                    v.visibility = 'followers'
                    and exists (
                      select 1 from public.follows f
                      where f.follower_user_id = (select auth.uid())
                        and f.followed_user_id = v.owner_user_id
                    )
                  )
                )
              )
            )
        )
        or exists (
          select 1
          from public.short_video_items s
          where s.media_asset_id = a.id
            and s.status = 'ready'
            and (
              s.owner_user_id = (select auth.uid())
              or (
                not private.nexora_pair_is_blocked((select auth.uid()), s.owner_user_id)
                and (
                  (
                    s.visibility = any (array['public'::text, 'unlisted'::text])
                    and (
                      coalesce((select p.account_private from public.profiles p where p.id = s.owner_user_id), false) = false
                      or exists (
                        select 1 from public.follows f
                        where f.follower_user_id = (select auth.uid())
                          and f.followed_user_id = s.owner_user_id
                      )
                    )
                  )
                  or (
                    s.visibility = 'followers'
                    and exists (
                      select 1 from public.follows f
                      where f.follower_user_id = (select auth.uid())
                        and f.followed_user_id = s.owner_user_id
                    )
                  )
                )
              )
            )
        )
      )
  )
);
