alter table public.video_library_items
  add column if not exists mux_upload_id text unique,
  add column if not exists mux_asset_id text unique,
  add column if not exists mux_playback_id text;

alter table public.video_stream_uploads
  drop constraint if exists video_stream_uploads_provider_check;

alter table public.video_stream_uploads
  add constraint video_stream_uploads_provider_check
  check (provider in ('cloudflare_stream','mux'));

create index if not exists video_library_items_mux_asset_idx
  on public.video_library_items(mux_asset_id)
  where mux_asset_id is not null;

create index if not exists video_library_items_mux_upload_idx
  on public.video_library_items(mux_upload_id)
  where mux_upload_id is not null;
