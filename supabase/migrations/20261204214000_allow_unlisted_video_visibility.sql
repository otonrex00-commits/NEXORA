alter table public.video_library_items drop constraint if exists video_library_items_visibility_check;
alter table public.video_library_items add constraint video_library_items_visibility_check
  check (visibility in ('public','unlisted','followers','private'));
