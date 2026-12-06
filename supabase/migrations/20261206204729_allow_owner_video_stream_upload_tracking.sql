drop policy if exists video_stream_uploads_owner_insert on public.video_stream_uploads;
create policy video_stream_uploads_owner_insert
on public.video_stream_uploads
for insert
to authenticated
with check (
  owner_user_id = (select auth.uid())
  and upload_status in ('created', 'uploading')
  and exists (
    select 1
    from public.video_library_items v
    where v.id = video_id
      and v.owner_user_id = (select auth.uid())
      and (
        (provider = 'mux' and v.mux_upload_id = provider_uid)
        or
        (provider = 'cloudflare_stream' and v.cloudflare_stream_uid = provider_uid)
      )
  )
);

drop policy if exists video_stream_uploads_owner_fail_upload on public.video_stream_uploads;
create policy video_stream_uploads_owner_fail_upload
on public.video_stream_uploads
for update
to authenticated
using (
  owner_user_id = (select auth.uid())
  and upload_status in ('created', 'uploading')
)
with check (
  owner_user_id = (select auth.uid())
  and upload_status in ('error', 'cancelled')
  and exists (
    select 1
    from public.video_library_items v
    where v.id = video_id
      and v.owner_user_id = (select auth.uid())
      and (
        (provider = 'mux' and v.mux_upload_id = provider_uid)
        or
        (provider = 'cloudflare_stream' and v.cloudflare_stream_uid = provider_uid)
      )
  )
);

grant insert, update on public.video_stream_uploads to authenticated;
