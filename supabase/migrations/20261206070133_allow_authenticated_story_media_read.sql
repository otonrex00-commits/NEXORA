-- Match private bucket story-media access to the stories table visibility rules.
drop policy if exists nexora_story_media_authenticated_read on storage.objects;

create policy nexora_story_media_authenticated_read
on storage.objects
for select
to authenticated
using (
  bucket_id = 'nexora-media'
  and (storage.foldername(name))[2] = 'stories'
  and exists (
    select 1
    from public.stories s
    where s.media_path = objects.name
      and s.expires_at > now()
      and (
        s.author_user_id = auth.uid()
        or coalesce(
          (select p.account_private from public.profiles p where p.id = s.author_user_id),
          false
        ) = false
        or exists (
          select 1
          from public.follows f
          where f.follower_user_id = auth.uid()
            and f.followed_user_id = s.author_user_id
        )
      )
  )
);
