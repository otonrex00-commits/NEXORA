drop policy if exists nexora_post_media_authenticated_read on storage.objects;
create policy nexora_post_media_authenticated_read
on storage.objects for select to authenticated
using (
  bucket_id = 'nexora-media'
  and (storage.foldername(name))[2] = 'posts'
  and exists (
    select 1 from public.posts p
    where objects.name = any(p.media_paths)
      and (
        p.author_user_id = (select auth.uid())
        or (
          not private.nexora_pair_is_blocked((select auth.uid()), p.author_user_id)
          and (
            (
              p.visibility = 'public'
              and (
                coalesce((select profile.account_private from public.profiles profile where profile.id = p.author_user_id), false) = false
                or exists (
                  select 1 from public.follows f
                  where f.follower_user_id = (select auth.uid())
                    and f.followed_user_id = p.author_user_id
                )
              )
            )
            or (
              p.visibility = 'followers'
              and exists (
                select 1 from public.follows f
                where f.follower_user_id = (select auth.uid())
                  and f.followed_user_id = p.author_user_id
              )
            )
          )
        )
      )
  )
);

drop policy if exists nexora_story_media_authenticated_read on storage.objects;
create policy nexora_story_media_authenticated_read
on storage.objects for select to authenticated
using (
  bucket_id = 'nexora-media'
  and (storage.foldername(name))[2] = 'stories'
  and exists (
    select 1 from public.stories s
    where s.media_path = objects.name
      and s.expires_at > now()
      and (
        s.author_user_id = (select auth.uid())
        or (
          not private.nexora_pair_is_blocked((select auth.uid()), s.author_user_id)
          and (
            coalesce((select p.account_private from public.profiles p where p.id = s.author_user_id), false) = false
            or exists (
              select 1 from public.follows f
              where f.follower_user_id = (select auth.uid())
                and f.followed_user_id = s.author_user_id
            )
          )
        )
      )
  )
);

drop policy if exists nexora_story_highlight_authenticated_read on storage.objects;
create policy nexora_story_highlight_authenticated_read
on storage.objects for select to authenticated
using (
  bucket_id = 'nexora-media'
  and exists (
    select 1
    from public.story_highlight_items i
    join public.story_highlights h on h.id = i.highlight_id
    where i.media_path = objects.name
      and (
        h.owner_user_id = (select auth.uid())
        or (
          not private.nexora_pair_is_blocked((select auth.uid()), h.owner_user_id)
          and (
            coalesce((select p.account_private from public.profiles p where p.id = h.owner_user_id), false) = false
            or exists (
              select 1 from public.follows f
              where f.follower_user_id = (select auth.uid())
                and f.followed_user_id = h.owner_user_id
            )
          )
        )
      )
  )
);
