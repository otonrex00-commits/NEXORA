alter table public.profiles
  add column if not exists cover_path text,
  add column if not exists profile_theme text not null default 'classic',
  add column if not exists pinned_post_ids uuid[] not null default '{}';
update public.profiles p
set cover_path = coalesce(p.cover_path, up.profile_cover_path),
    profile_theme = coalesce(up.profile_theme, p.profile_theme),
    pinned_post_ids = coalesce(up.pinned_post_ids, p.pinned_post_ids)
from public.user_preferences up
where up.user_id = p.id;

create or replace function private.nexora_pair_is_blocked(user_a uuid, user_b uuid)
returns boolean language sql stable security definer set search_path = public, private as $$
  select exists (
    select 1 from public.blocked_users b
    where (b.blocker_user_id = user_a and b.blocked_user_id = user_b)
       or (b.blocker_user_id = user_b and b.blocked_user_id = user_a)
  );
$$;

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
            or coalesce((
              select up.allow_message_requests
              from public.user_preferences up
              where up.user_id = conversation_members.user_id
            ), true)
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

drop policy if exists messages_insert_member_sender on public.messages;
create policy messages_insert_member_sender on public.messages
for insert to authenticated
with check (
  sender_user_id = auth.uid()
  and exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = messages.conversation_id and cm.user_id = auth.uid()
  )
  and not exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = messages.conversation_id
      and cm.user_id <> auth.uid()
      and private.nexora_pair_is_blocked(auth.uid(), cm.user_id)
  )
);

drop policy if exists posts_public_or_own_select on public.posts;
create policy posts_public_or_own_select on public.posts
for select to authenticated
using (
  author_user_id = auth.uid()
  or (
    visibility = 'public'
    and coalesce((select up.account_private from public.user_preferences up where up.user_id = posts.author_user_id), false) = false
  )
  or (
    visibility = 'followers'
    and exists (
      select 1 from public.follows f
      where f.follower_user_id = auth.uid() and f.followed_user_id = posts.author_user_id
    )
  )
  or (
    coalesce((select up.account_private from public.user_preferences up where up.user_id = posts.author_user_id), false) = true
    and exists (
      select 1 from public.follows f
      where f.follower_user_id = auth.uid() and f.followed_user_id = posts.author_user_id
    )
  )
);
