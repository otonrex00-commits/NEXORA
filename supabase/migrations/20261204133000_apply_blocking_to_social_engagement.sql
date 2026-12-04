drop policy if exists comments_insert_visible_posts on public.post_comments;
create policy comments_insert_visible_posts on public.post_comments
for insert to authenticated with check (
  author_user_id = auth.uid()
  and exists (
    select 1 from public.posts p
    where p.id = post_comments.post_id
      and (
        p.author_user_id = auth.uid()
        or (p.visibility = 'public' and coalesce((select pr.account_private from public.profiles pr where pr.id = p.author_user_id), false) = false)
        or (p.visibility = 'followers' and exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = p.author_user_id))
      )
      and not private.nexora_pair_is_blocked(auth.uid(), p.author_user_id)
  )
);

drop policy if exists reactions_insert_visible_posts on public.post_reactions;
create policy reactions_insert_visible_posts on public.post_reactions
for insert to authenticated with check (
  user_id = auth.uid()
  and exists (
    select 1 from public.posts p
    where p.id = post_reactions.post_id
      and (
        p.author_user_id = auth.uid()
        or (p.visibility = 'public' and coalesce((select pr.account_private from public.profiles pr where pr.id = p.author_user_id), false) = false)
        or (p.visibility = 'followers' and exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = p.author_user_id))
      )
      and not private.nexora_pair_is_blocked(auth.uid(), p.author_user_id)
  )
);

drop policy if exists video_comments_insert_self on public.video_comments;
create policy video_comments_insert_self on public.video_comments
for insert to authenticated with check (
  author_user_id = auth.uid()
  and exists (select 1 from public.video_library_items v
    where v.id = video_id and v.status = 'ready' and v.visibility = 'public'
      and not private.nexora_pair_is_blocked(auth.uid(), v.owner_user_id))
);

drop policy if exists video_reactions_insert_self on public.video_reactions;
create policy video_reactions_insert_self on public.video_reactions
for insert to authenticated with check (
  user_id = auth.uid()
  and exists (select 1 from public.video_library_items v
    where v.id = video_id and v.status = 'ready' and v.visibility = 'public'
      and not private.nexora_pair_is_blocked(auth.uid(), v.owner_user_id))
);

drop policy if exists video_comments_suspension_lockout on public.video_comments;
create policy video_comments_suspension_lockout on public.video_comments
for all to authenticated using (not private.current_user_is_suspended())
with check (not private.current_user_is_suspended());
drop policy if exists video_reactions_suspension_lockout on public.video_reactions;
create policy video_reactions_suspension_lockout on public.video_reactions
for all to authenticated using (not private.current_user_is_suspended())
with check (not private.current_user_is_suspended());
