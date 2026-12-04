create or replace function private.validate_video_engagement_target()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.video_kind = 'short' then
    if not exists (select 1 from public.short_video_items s where s.id=new.video_id and s.status='ready' and s.visibility='public') then
      raise exception 'Short is not available for reactions';
    end if;
  else
    if not exists (select 1 from public.video_library_items v where v.id=new.video_id and v.status='ready' and v.visibility='public') then
      raise exception 'Video is not available for reactions';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function private.validate_video_engagement_target() from public,anon,authenticated;
drop trigger if exists validate_video_engagement_target on public.video_engagement;
create trigger validate_video_engagement_target
before insert or update of video_id,video_kind on public.video_engagement
for each row execute function private.validate_video_engagement_target();
