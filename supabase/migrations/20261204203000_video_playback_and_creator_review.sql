-- Enable authenticated playback for approved public videos only.
drop policy if exists media_public_ready_video_select on public.media_assets;
create policy media_public_ready_video_select on public.media_assets
for select to authenticated
using (
  exists (select 1 from public.video_library_items v where v.media_asset_id = media_assets.id and v.status = 'ready' and v.visibility = 'public')
  or exists (select 1 from public.short_video_items s where s.media_asset_id = media_assets.id and s.status = 'ready' and s.visibility = 'public')
);
drop policy if exists nexora_media_public_ready_video_select on storage.objects;
create policy nexora_media_public_ready_video_select on storage.objects
for select to authenticated
using (
  bucket_id = 'nexora-media'
  and exists (
    select 1 from public.media_assets a
    where a.storage_path = objects.name
      and (
        exists (select 1 from public.video_library_items v where v.media_asset_id = a.id and v.status = 'ready' and v.visibility = 'public')
        or exists (select 1 from public.short_video_items s where s.media_asset_id = a.id and s.status = 'ready' and s.visibility = 'public')
      )
  )
);
alter table public.video_comments drop constraint if exists video_comments_video_id_fkey;
create or replace function private.validate_video_comment_target()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.video_kind = 'short' then
    if not exists (select 1 from public.short_video_items s where s.id = new.video_id and s.status = 'ready' and s.visibility = 'public') then
      raise exception 'Short is not available for comments';
    end if;
  else
    if not exists (select 1 from public.video_library_items v where v.id = new.video_id and v.status = 'ready' and v.visibility = 'public') then
      raise exception 'Video is not available for comments';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function private.validate_video_comment_target() from public, anon, authenticated;
drop trigger if exists validate_video_comment_target on public.video_comments;
create trigger validate_video_comment_target before insert or update of video_id, video_kind on public.video_comments for each row execute function private.validate_video_comment_target();
drop policy if exists video_comments_insert_short on public.video_comments;
create policy video_comments_insert_short on public.video_comments for insert to authenticated
with check (author_user_id = (select auth.uid()) and video_kind = 'short'
  and exists (select 1 from public.short_video_items s where s.id = video_comments.video_id and s.status = 'ready' and s.visibility = 'public'));

drop policy if exists creator_verification_admin_read on public.creator_verification_requests;
create policy creator_verification_admin_read on public.creator_verification_requests
for select to authenticated using ((select auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists creator_verification_admin_update on public.creator_verification_requests;
create policy creator_verification_admin_update on public.creator_verification_requests
for update to authenticated using ((select auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((select auth.jwt()->'app_metadata'->>'role') = 'admin' and status in ('verified','rejected','revoked'));
grant select, update on public.creator_verification_requests to authenticated;

create or replace function private.sync_creator_verification_badge()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'verified' then
    insert into public.creator_verification_badges(user_id, scope, verified_at)
    values (new.user_id, new.scope, coalesce(new.reviewed_at, now()))
    on conflict (user_id, scope) do update set verified_at = excluded.verified_at;
  else
    delete from public.creator_verification_badges where user_id = new.user_id and scope = new.scope;
  end if;
  return new;
end;
$$;
revoke all on function private.sync_creator_verification_badge() from public, anon, authenticated;
drop trigger if exists sync_creator_verification_badge on public.creator_verification_requests;
create trigger sync_creator_verification_badge after update of status on public.creator_verification_requests
for each row execute function private.sync_creator_verification_badge();
