-- Remove the broad ALL policy: it allowed a user to insert comments on
-- any video by setting author_user_id to their own id. Inserts now require
-- an accessible, ready, public video of the matching kind.
drop policy if exists video_comments_owner_write on public.video_comments;
drop policy if exists video_comments_insert_self on public.video_comments;
drop policy if exists video_comments_insert_short on public.video_comments;
drop policy if exists video_comments_delete_self on public.video_comments;
drop policy if exists video_comments_read on public.video_comments;
drop policy if exists video_comments_select_visible on public.video_comments;

create policy video_comments_insert_visible on public.video_comments
for insert to authenticated
with check (
  author_user_id = (select auth.uid())
  and (
    (
      video_kind = 'full'
      and exists (
        select 1 from public.video_library_items v
        where v.id = video_comments.video_id
          and v.status = 'ready'
          and v.visibility = 'public'
          and not private.nexora_pair_is_blocked((select auth.uid()), v.owner_user_id)
      )
    )
    or
    (
      video_kind = 'short'
      and exists (
        select 1 from public.short_video_items s
        where s.id = video_comments.video_id
          and s.status = 'ready'
          and s.visibility = 'public'
      )
    )
  )
  and (
    parent_comment_id is null
    or exists (
      select 1 from public.video_comments parent
      where parent.id = video_comments.parent_comment_id
        and parent.video_id = video_comments.video_id
    )
  )
);

create policy video_comments_owner_delete on public.video_comments
for delete to authenticated
using (author_user_id = (select auth.uid()));

create policy video_comments_visible_select on public.video_comments
for select to authenticated
using (
  author_user_id = (select auth.uid())
  or exists (
    select 1 from public.short_video_items s
    where s.id = video_comments.video_id
      and s.status = 'ready'
      and s.visibility = any (array['public'::text,'unlisted'::text])
  )
  or exists (
    select 1 from public.video_library_items v
    where v.id = video_comments.video_id
      and (
        (v.status = 'ready' and v.visibility = any (array['public'::text,'unlisted'::text]))
        or v.owner_user_id = (select auth.uid())
      )
  )
);
