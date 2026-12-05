-- Store Mux processing and signed-playback identifiers for Shorts.
alter table public.short_video_items
  add column if not exists mux_upload_id text unique,
  add column if not exists mux_asset_id text unique,
  add column if not exists mux_playback_id text,
  add column if not exists processing_error text;

create index if not exists short_video_items_mux_asset_idx
  on public.short_video_items(mux_asset_id)
  where mux_asset_id is not null;

create index if not exists short_video_items_mux_upload_idx
  on public.short_video_items(mux_upload_id)
  where mux_upload_id is not null;
