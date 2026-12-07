drop policy if exists video_engagement_owner_write on public.video_engagement;
create policy video_engagement_owner_insert on public.video_engagement for insert to authenticated
with check (user_id = (select auth.uid()));
create policy video_engagement_owner_update on public.video_engagement for update to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));
create policy video_engagement_owner_delete on public.video_engagement for delete to authenticated
using (user_id = (select auth.uid()));

-- Suspended accounts cannot like, react to, or otherwise engage with videos.
drop policy if exists video_engagement_suspension_lockout on public.video_engagement;
create policy video_engagement_suspension_lockout on public.video_engagement
as restrictive for all to authenticated
using (not private.current_user_is_suspended())
with check (not private.current_user_is_suspended());
