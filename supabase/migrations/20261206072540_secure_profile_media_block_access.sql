-- Keep profile avatar and cover files inaccessible across blocked relationships.
drop policy if exists nexora_profile_avatar_authenticated_read on storage.objects;
create policy nexora_profile_avatar_authenticated_read
on storage.objects
for select
to authenticated
using (
  bucket_id = 'nexora-media'
  and (storage.foldername(name))[2] = 'profile'
  and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and not private.nexora_pair_is_blocked(
    auth.uid(),
    ((storage.foldername(name))[1])::uuid
  )
);
