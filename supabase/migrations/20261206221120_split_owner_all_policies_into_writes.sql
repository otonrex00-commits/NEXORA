-- Replace owner ALL policies with explicit write policies. Read access is
-- already provided by the matching owner/public SELECT policies.
drop policy if exists events_owner_manage on public.events;
create policy events_owner_insert on public.events for insert to authenticated
with check (owner_user_id = (select auth.uid()));
create policy events_owner_update on public.events for update to authenticated
using (owner_user_id = (select auth.uid()))
with check (owner_user_id = (select auth.uid()));
create policy events_owner_delete on public.events for delete to authenticated
using (owner_user_id = (select auth.uid()));

drop policy if exists live_host_manage on public.live_sessions;
create policy live_host_insert on public.live_sessions for insert to authenticated
with check (host_user_id = (select auth.uid()));
create policy live_host_update on public.live_sessions for update to authenticated
using (host_user_id = (select auth.uid()))
with check (host_user_id = (select auth.uid()));
create policy live_host_delete on public.live_sessions for delete to authenticated
using (host_user_id = (select auth.uid()));

drop policy if exists channels_owner_manage on public.video_channels;
create policy channels_owner_insert on public.video_channels for insert to authenticated
with check (owner_user_id = (select auth.uid()));
create policy channels_owner_update on public.video_channels for update to authenticated
using (owner_user_id = (select auth.uid()))
with check (owner_user_id = (select auth.uid()));
create policy channels_owner_delete on public.video_channels for delete to authenticated
using (owner_user_id = (select auth.uid()));

drop policy if exists story_highlights_owner_manage on public.story_highlights;
create policy story_highlights_owner_insert on public.story_highlights for insert to authenticated
with check (owner_user_id = (select auth.uid()));
create policy story_highlights_owner_update on public.story_highlights for update to authenticated
using (owner_user_id = (select auth.uid()))
with check (owner_user_id = (select auth.uid()));
create policy story_highlights_owner_delete on public.story_highlights for delete to authenticated
using (owner_user_id = (select auth.uid()));

drop policy if exists story_highlight_items_owner_manage on public.story_highlight_items;
create policy story_highlight_items_owner_insert on public.story_highlight_items for insert to authenticated
with check (
  owner_user_id = (select auth.uid())
  and exists (
    select 1 from public.story_highlights h
    where h.id = story_highlight_items.highlight_id
      and h.owner_user_id = (select auth.uid())
  )
);
create policy story_highlight_items_owner_update on public.story_highlight_items for update to authenticated
using (owner_user_id = (select auth.uid()))
with check (
  owner_user_id = (select auth.uid())
  and exists (
    select 1 from public.story_highlights h
    where h.id = story_highlight_items.highlight_id
      and h.owner_user_id = (select auth.uid())
  )
);
create policy story_highlight_items_owner_delete on public.story_highlight_items for delete to authenticated
using (owner_user_id = (select auth.uid()));
