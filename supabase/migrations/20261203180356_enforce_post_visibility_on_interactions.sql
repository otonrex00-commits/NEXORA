drop policy if exists comments_insert_self on public.post_comments;
create policy comments_insert_visible_posts on public.post_comments for insert to authenticated
with check (author_user_id=(select auth.uid()) and exists (
 select 1 from public.posts p where p.id=post_comments.post_id
 and (p.visibility='public' or p.author_user_id=(select auth.uid())
 or (p.visibility='followers' and exists (select 1 from public.follows f
 where f.follower_user_id=(select auth.uid()) and f.followed_user_id=p.author_user_id)))
));
drop policy if exists comments_update_self on public.post_comments;
create policy comments_update_visible_posts on public.post_comments for update to authenticated
using (author_user_id=(select auth.uid()) and exists (
 select 1 from public.posts p where p.id=post_comments.post_id
 and (p.visibility='public' or p.author_user_id=(select auth.uid())
 or (p.visibility='followers' and exists (select 1 from public.follows f
 where f.follower_user_id=(select auth.uid()) and f.followed_user_id=p.author_user_id)))
)) with check (author_user_id=(select auth.uid()));

drop policy if exists reactions_insert_self on public.post_reactions;
create policy reactions_insert_visible_posts on public.post_reactions for insert to authenticated
with check (user_id=(select auth.uid()) and exists (
 select 1 from public.posts p where p.id=post_reactions.post_id
 and (p.visibility='public' or p.author_user_id=(select auth.uid())
 or (p.visibility='followers' and exists (select 1 from public.follows f
 where f.follower_user_id=(select auth.uid()) and f.followed_user_id=p.author_user_id)))
));
