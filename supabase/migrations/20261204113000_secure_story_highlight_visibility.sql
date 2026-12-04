drop policy if exists story_highlights_read_authenticated on public.story_highlights;
create policy story_highlights_read_authenticated on public.story_highlights
for select to authenticated
using (
  owner_user_id = auth.uid()
  or coalesce((select up.account_private from public.user_preferences up where up.user_id = story_highlights.owner_user_id), false) = false
  or exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = story_highlights.owner_user_id)
);
drop policy if exists story_highlight_items_read_authenticated on public.story_highlight_items;
create policy story_highlight_items_read_authenticated on public.story_highlight_items
for select to authenticated
using (
  owner_user_id = auth.uid()
  or exists (select 1 from public.story_highlights h where h.id = story_highlight_items.highlight_id)
);
drop policy if exists nexora_story_highlight_authenticated_read on storage.objects;
create policy nexora_story_highlight_authenticated_read on storage.objects
for select to authenticated
using (
  bucket_id = 'nexora-media'
  and exists (
    select 1 from public.story_highlight_items i
    join public.story_highlights h on h.id = i.highlight_id
    where i.media_path = storage.objects.name
      and (
        h.owner_user_id = auth.uid()
        or coalesce((select up.account_private from public.user_preferences up where up.user_id = h.owner_user_id), false) = false
        or exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = h.owner_user_id)
      )
  )
);
