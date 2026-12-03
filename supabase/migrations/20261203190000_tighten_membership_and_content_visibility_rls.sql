-- Correct membership correlation and private-content visibility.
drop policy if exists circle_posts_insert_members on public.circle_posts;
create policy circle_posts_insert_members on public.circle_posts for insert to authenticated
with check (author_user_id=auth.uid() and exists (
 select 1 from public.circle_members cm where cm.circle_id=circle_posts.circle_id and cm.user_id=auth.uid()
));
drop policy if exists circle_posts_select_members on public.circle_posts;
create policy circle_posts_select_members on public.circle_posts for select to authenticated
using (exists (select 1 from public.circle_members cm where cm.circle_id=circle_posts.circle_id and cm.user_id=auth.uid()));

drop policy if exists messages_insert_member_sender on public.messages;
create policy messages_insert_member_sender on public.messages for insert to authenticated
with check (sender_user_id=auth.uid() and exists (
 select 1 from public.conversation_members cm where cm.conversation_id=messages.conversation_id and cm.user_id=auth.uid()
));
drop policy if exists messages_select_member on public.messages;
create policy messages_select_member on public.messages for select to authenticated
using (exists (select 1 from public.conversation_members cm where cm.conversation_id=messages.conversation_id and cm.user_id=auth.uid()));

drop policy if exists circle_members_insert_self on public.circle_members;
create policy circle_members_insert_self on public.circle_members for insert to authenticated
with check (user_id=auth.uid() and exists (
 select 1 from public.circles c where c.id=circle_members.circle_id
 and (c.visibility='public' or c.owner_user_id=auth.uid())
));

drop policy if exists comments_select_authenticated on public.post_comments;
create policy comments_select_visible_posts on public.post_comments for select to authenticated
using (exists (select 1 from public.posts p where p.id=post_comments.post_id
 and (p.visibility='public' or p.author_user_id=auth.uid()
 or (p.visibility='followers' and exists (select 1 from public.follows f
 where f.follower_user_id=auth.uid() and f.followed_user_id=p.author_user_id)))));

drop policy if exists reactions_select_authenticated on public.post_reactions;
create policy reactions_select_visible_posts on public.post_reactions for select to authenticated
using (exists (select 1 from public.posts p where p.id=post_reactions.post_id
 and (p.visibility='public' or p.author_user_id=auth.uid()
 or (p.visibility='followers' and exists (select 1 from public.follows f
 where f.follower_user_id=auth.uid() and f.followed_user_id=p.author_user_id)))));
