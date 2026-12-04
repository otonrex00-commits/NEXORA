drop policy if exists posts_public_or_own_select on public.posts;
create policy posts_public_or_own_select on public.posts
for select to authenticated
using (
  author_user_id = auth.uid()
  or (
    visibility = 'public'
    and (
      coalesce((select p.account_private from public.profiles p where p.id = posts.author_user_id), false) = false
      or exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = posts.author_user_id)
    )
  )
  or (
    visibility = 'followers'
    and exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = posts.author_user_id)
  )
);
