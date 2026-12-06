-- Allow Shorts uploads to record a terminal failure state.
alter table public.short_video_items
  drop constraint if exists short_video_items_status_check;

alter table public.short_video_items
  add constraint short_video_items_status_check
  check (
    status = any (
      array[
        'draft'::text,
        'processing'::text,
        'ready'::text,
        'failed'::text,
        'rejected'::text,
        'removed'::text
      ]
    )
  );
