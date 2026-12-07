-- Engagement writes must reference a ready video the user can actually access.
-- The EXISTS subqueries inherit the parent video's RLS visibility/block rules.
drop policy if exists video_engagement_owner_insert on public.video_engagement;
create policy video_engagement_owner_insert on public.video_engagement
for insert to authenticated
with check (
  user_id = (select auth.uid())
  and (
    (
      video_kind = 'short'
      and exists (
        select 1 from public.short_video_items s
        where s.id = video_engagement.video_id and s.status = 'ready'
      )
    )
    or
    (
      video_kind = 'full'
      and exists (
        select 1 from public.video_library_items v
        where v.id = video_engagement.video_id and v.status = 'ready'
      )
    )
  )
);

drop policy if exists video_engagement_owner_update on public.video_engagement;
create policy video_engagement_owner_update on public.video_engagement
for update to authenticated
using (user_id = (select auth.uid()))
with check (
  user_id = (select auth.uid())
  and (
    (
      video_kind = 'short'
      and exists (
        select 1 from public.short_video_items s
        where s.id = video_engagement.video_id and s.status = 'ready'
      )
    )
    or
    (
      video_kind = 'full'
      and exists (
        select 1 from public.video_library_items v
        where v.id = video_engagement.video_id and v.status = 'ready'
      )
    )
  )
);

-- Reuse parent RLS for visibility, including follower-only videos.
drop policy if exists video_engagement_read on public.video_engagement;
create policy video_engagement_read on public.video_engagement
for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.short_video_items s
    where s.id = video_engagement.video_id and s.status = 'ready'
  )
  or exists (
    select 1 from public.video_library_items v
    where v.id = video_engagement.video_id and v.status = 'ready'
  )
);
