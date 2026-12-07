drop policy if exists video_reactions_insert_self on public.video_reactions;
create policy video_reactions_insert_self on public.video_reactions
for insert to authenticated
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.video_library_items v
    where v.id = video_reactions.video_id and v.status = 'ready'
  )
);

drop policy if exists video_reactions_update_self on public.video_reactions;
create policy video_reactions_update_self on public.video_reactions
for update to authenticated
using (user_id = (select auth.uid()))
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.video_library_items v
    where v.id = video_reactions.video_id and v.status = 'ready'
  )
);

drop policy if exists video_reactions_select_visible on public.video_reactions;
create policy video_reactions_select_visible on public.video_reactions
for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.video_library_items v
    where v.id = video_reactions.video_id and v.status = 'ready'
  )
);
