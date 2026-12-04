alter table public.profiles
  add column if not exists account_private boolean not null default false;
update public.profiles p
set account_private = coalesce(up.account_private, false)
from public.user_preferences up where up.user_id = p.id;

create or replace function private.nexora_accepts_message_requests(target_user uuid)
returns boolean language sql stable security definer set search_path = public, private as $$
  select coalesce((select up.allow_message_requests from public.user_preferences up where up.user_id = target_user), true);
$$;

drop policy if exists follows_insert_self on public.follows;
create policy follows_insert_self on public.follows
for insert to authenticated
with check (
  follower_user_id = auth.uid()
  and not private.nexora_pair_is_blocked(follower_user_id, followed_user_id)
  and (
    coalesce((select p.account_private from public.profiles p where p.id = followed_user_id), false) = false
    or exists (
      select 1 from public.follow_requests fr
      where fr.requester_user_id = follower_user_id
        and fr.target_user_id = followed_user_id
        and fr.status = 'accepted'
    )
  )
);

drop policy if exists follow_requests_create_self on public.follow_requests;
create policy follow_requests_create_self on public.follow_requests
for insert to authenticated with check (
  requester_user_id = auth.uid()
  and status = 'pending'
  and not private.nexora_pair_is_blocked(auth.uid(), target_user_id)
  and coalesce((select p.account_private from public.profiles p where p.id = target_user_id), false)
);

drop policy if exists stories_select_authenticated on public.stories;
create policy stories_select_authenticated on public.stories
for select to authenticated
using (
  expires_at > now()
  and (
    author_user_id = auth.uid()
    or coalesce((select p.account_private from public.profiles p where p.id = stories.author_user_id), false) = false
    or exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = stories.author_user_id)
  )
);

drop policy if exists posts_public_or_own_select on public.posts;
create policy posts_public_or_own_select on public.posts
for select to authenticated
using (
  author_user_id = auth.uid()
  or (
    visibility = 'public'
    and coalesce((select p.account_private from public.profiles p where p.id = posts.author_user_id), false) = false
  )
  or (
    visibility = 'followers'
    and exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = posts.author_user_id)
  )
  or (
    coalesce((select p.account_private from public.profiles p where p.id = posts.author_user_id), false) = true
    and exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = posts.author_user_id)
  )
);

drop policy if exists story_highlights_read_authenticated on public.story_highlights;
create policy story_highlights_read_authenticated on public.story_highlights
for select to authenticated
using (
  owner_user_id = auth.uid()
  or coalesce((select p.account_private from public.profiles p where p.id = story_highlights.owner_user_id), false) = false
  or exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = story_highlights.owner_user_id)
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
        or coalesce((select p.account_private from public.profiles p where p.id = h.owner_user_id), false) = false
        or exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = h.owner_user_id)
      )
  )
);

drop policy if exists members_insert_owner on public.conversation_members;
create policy members_insert_owner on public.conversation_members
for insert to authenticated
with check (
  exists (
    select 1 from public.conversations c
    where c.id = conversation_members.conversation_id
      and c.created_by = auth.uid()
      and (
        conversation_members.user_id = auth.uid()
        or (
          not private.nexora_pair_is_blocked(auth.uid(), conversation_members.user_id)
          and (
            c.conversation_type <> 'direct'
            or private.nexora_accepts_message_requests(conversation_members.user_id)
            or exists (
              select 1 from public.follows f
              where f.follower_user_id = conversation_members.user_id
                and f.followed_user_id = auth.uid()
            )
          )
        )
      )
  )
);
