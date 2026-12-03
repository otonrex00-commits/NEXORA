create or replace function private.can_access_conversation_media(target_path text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when (storage.foldername(target_path))[2] = 'chat'
      and (storage.foldername(target_path))[3] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then private.is_conversation_member(((storage.foldername(target_path))[3])::uuid)
    else false
  end;
$$;

grant execute on function private.can_access_conversation_media(text) to authenticated;

drop policy if exists nexora_media_owner_select on storage.objects;
create policy nexora_media_owner_select on storage.objects
for select to authenticated
using (
  bucket_id = 'nexora-media'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or private.can_access_conversation_media(name)
  )
);
