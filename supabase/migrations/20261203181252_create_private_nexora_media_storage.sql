insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('nexora-media','nexora-media',false,52428800,
 array['image/jpeg','image/png','image/webp','video/mp4','video/quicktime'])
on conflict (id) do update set public=false,file_size_limit=52428800,
 allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists nexora_media_owner_insert on storage.objects;
create policy nexora_media_owner_insert on storage.objects for insert to authenticated
with check (bucket_id='nexora-media' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists nexora_media_owner_select on storage.objects;
create policy nexora_media_owner_select on storage.objects for select to authenticated
using (bucket_id='nexora-media' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists nexora_media_owner_delete on storage.objects;
create policy nexora_media_owner_delete on storage.objects for delete to authenticated
using (bucket_id='nexora-media' and (storage.foldername(name))[1]=auth.uid()::text);
