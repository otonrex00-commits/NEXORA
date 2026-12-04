create table if not exists public.follow_requests (
  id uuid primary key default gen_random_uuid(),
  requester_user_id uuid not null references auth.users(id) on delete cascade,
  target_user_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','declined')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint follow_requests_no_self check (requester_user_id <> target_user_id),
  constraint follow_requests_unique_pair unique (requester_user_id, target_user_id)
);
alter table public.follow_requests enable row level security;
drop policy if exists follow_requests_read_participants on public.follow_requests;
create policy follow_requests_read_participants on public.follow_requests
for select to authenticated using (requester_user_id = auth.uid() or target_user_id = auth.uid());
drop policy if exists follow_requests_create_self on public.follow_requests;
create policy follow_requests_create_self on public.follow_requests
for insert to authenticated with check (
  requester_user_id = auth.uid()
  and status = 'pending'
  and not private.nexora_pair_is_blocked(auth.uid(), target_user_id)
  and coalesce((select up.account_private from public.user_preferences up where up.user_id = target_user_id), false)
);
drop policy if exists follow_requests_target_update on public.follow_requests;
create policy follow_requests_target_update on public.follow_requests
for update to authenticated using (target_user_id = auth.uid())
with check (target_user_id = auth.uid());

drop policy if exists follows_insert_self on public.follows;
create policy follows_insert_self on public.follows
for insert to authenticated
with check (
  follower_user_id = auth.uid()
  and not private.nexora_pair_is_blocked(follower_user_id, followed_user_id)
  and (
    coalesce((select up.account_private from public.user_preferences up where up.user_id = followed_user_id), false) = false
    or exists (
      select 1 from public.follow_requests fr
      where fr.requester_user_id = follower_user_id
        and fr.target_user_id = followed_user_id
        and fr.status = 'accepted'
    )
  )
);

drop policy if exists stories_select_authenticated on public.stories;
create policy stories_select_authenticated on public.stories
for select to authenticated
using (
  expires_at > now()
  and (
    author_user_id = auth.uid()
    or coalesce((select up.account_private from public.user_preferences up where up.user_id = stories.author_user_id), false) = false
    or exists (select 1 from public.follows f where f.follower_user_id = auth.uid() and f.followed_user_id = stories.author_user_id)
  )
);

create or replace function public.notify_follow_request()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications(recipient_user_id, actor_user_id, notification_type, entity_id, title, body)
  values (new.target_user_id, new.requester_user_id, 'follow_request', new.id,
    'Follow request', 'Someone requested to follow your private account.');
  return new;
end;
$$;
drop trigger if exists follow_requests_notify on public.follow_requests;
create trigger follow_requests_notify after insert on public.follow_requests
for each row execute function public.notify_follow_request();
