-- Server-managed moderation gate for public video publication.
create or replace function private.guard_video_ready_status()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.status = 'ready' and (tg_op = 'INSERT' or old.status is distinct from 'ready')
     and coalesce(auth.jwt()->'app_metadata'->>'role','') <> 'admin' then
    raise exception 'Only an authorized NEXORA admin can approve video publication';
  end if;
  return new;
end;
$$;
revoke all on function private.guard_video_ready_status() from public, anon, authenticated;
drop trigger if exists guard_short_video_ready_status on public.short_video_items;
create trigger guard_short_video_ready_status before insert or update of status
on public.short_video_items for each row execute function private.guard_video_ready_status();
drop trigger if exists guard_full_video_ready_status on public.video_library_items;
create trigger guard_full_video_ready_status before insert or update of status
on public.video_library_items for each row execute function private.guard_video_ready_status();

drop policy if exists short_video_admin_read on public.short_video_items;
create policy short_video_admin_read on public.short_video_items for select to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists short_video_admin_update on public.short_video_items;
create policy short_video_admin_update on public.short_video_items for update to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((select auth.jwt()->'app_metadata'->>'role') = 'admin' and status in ('ready','rejected','removed'));

drop policy if exists full_video_admin_read on public.video_library_items;
create policy full_video_admin_read on public.video_library_items for select to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists full_video_admin_update on public.video_library_items;
create policy full_video_admin_update on public.video_library_items for update to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((select auth.jwt()->'app_metadata'->>'role') = 'admin' and status in ('ready','failed','removed'));

drop policy if exists media_admin_read on public.media_assets;
create policy media_admin_read on public.media_assets for select to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists nexora_media_admin_read on storage.objects;
create policy nexora_media_admin_read on storage.objects for select to authenticated
using (bucket_id='nexora-media' and (select auth.jwt()->'app_metadata'->>'role') = 'admin');

grant select, update on public.short_video_items, public.video_library_items to authenticated;
