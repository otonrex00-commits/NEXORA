create policy "nexora_profile_avatar_authenticated_read"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'nexora-media'
  and (storage.foldername(name))[2] = 'profile'
);
