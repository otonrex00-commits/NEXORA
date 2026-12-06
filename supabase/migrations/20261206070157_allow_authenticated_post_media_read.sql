-- Match private bucket post-media access to the posts table visibility rules.
drop policy if exists nexora_post_media_authenticated_read on storage.objects;

create policy nexora_post_media_authenticated_read
on storage.objects
for select
to authenticated
using (
  bucket_id = 'nexora-media'
  and (storage.foldername(name))[2] = 'posts'
  and exists (
    select 1
    from public.posts p
    where objects.name = any(p.media_paths)
      and (
        p.author_user_id = auth.uid()
        or (
          p.visibility = 'public'
          and (
            coalesce(
              (select profile.account_private
               from public.profiles profile
               where profile.id = p.author_user_id),
              false
            ) = false
            or exists (
              select 1
              from public.follows f
              where f.follower_user_id = auth.uid()
                and f.followed_user_id = p.author_user_id
            )
          )
        )
        or (
          p.visibility = 'followers'
          and exists (
            select 1
            from public.follows f
            where f.follower_user_id = auth.uid()
              and f.followed_user_id = p.author_user_id
          )
        )
      )
  )
);
