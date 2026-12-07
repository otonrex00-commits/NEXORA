select set_config('request.jwt.claims', '{"role":"service_role"}', true);

update public.short_video_items
set status = 'ready'
where status = 'processing'
  and mux_playback_id is not null
  and processing_error is null;

select set_config('request.jwt.claims', '{}', true);
