create table if not exists public.video_reactions (
  video_id uuid not null references public.video_library_items(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  reaction text not null default 'like' check (reaction in ('like','love','laugh','wow','support')),
  created_at timestamptz not null default now(),
  primary key (video_id, user_id)
);
alter table public.video_reactions enable row level security;
drop policy if exists video_reactions_select_visible on public.video_reactions;
create policy video_reactions_select_visible on public.video_reactions
for select to authenticated using (
  exists (select 1 from public.video_library_items v where v.id = video_id
    and ((v.status = 'ready' and v.visibility = 'public') or v.owner_user_id = auth.uid()))
);
drop policy if exists video_reactions_insert_self on public.video_reactions;
create policy video_reactions_insert_self on public.video_reactions
for insert to authenticated with check (
  user_id = auth.uid()
  and exists (select 1 from public.video_library_items v where v.id = video_id
    and v.status = 'ready' and v.visibility = 'public')
);
drop policy if exists video_reactions_update_self on public.video_reactions;
create policy video_reactions_update_self on public.video_reactions
for update to authenticated using (user_id = auth.uid())
with check (user_id = auth.uid());
drop policy if exists video_reactions_delete_self on public.video_reactions;
create policy video_reactions_delete_self on public.video_reactions
for delete to authenticated using (user_id = auth.uid());

create table if not exists public.video_comments (
  id uuid primary key default gen_random_uuid(),
  video_id uuid not null references public.video_library_items(id) on delete cascade,
  author_user_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists video_comments_video_created_idx on public.video_comments(video_id, created_at desc);
alter table public.video_comments enable row level security;
drop policy if exists video_comments_select_visible on public.video_comments;
create policy video_comments_select_visible on public.video_comments
for select to authenticated using (
  exists (select 1 from public.video_library_items v where v.id = video_id
    and ((v.status = 'ready' and v.visibility = 'public') or v.owner_user_id = auth.uid()))
);
drop policy if exists video_comments_insert_self on public.video_comments;
create policy video_comments_insert_self on public.video_comments
for insert to authenticated with check (
  author_user_id = auth.uid()
  and exists (select 1 from public.video_library_items v where v.id = video_id
    and v.status = 'ready' and v.visibility = 'public')
);
drop policy if exists video_comments_delete_self on public.video_comments;
create policy video_comments_delete_self on public.video_comments
for delete to authenticated using (author_user_id = auth.uid());

create or replace function public.notify_video_engagement()
returns trigger language plpgsql security definer set search_path = public as $$
declare video_owner uuid; actor uuid;
begin
  if tg_table_name = 'video_reactions' then
    actor := new.user_id;
  else
    actor := new.author_user_id;
  end if;
  select owner_user_id into video_owner from public.video_library_items where id = new.video_id;
  if video_owner is not null and video_owner <> actor then
    insert into public.notifications(recipient_user_id, actor_user_id, notification_type, entity_id, title, body)
    values (video_owner, actor,
      case when tg_table_name = 'video_reactions' then 'video_reaction' else 'video_comment' end,
      new.video_id,
      case when tg_table_name = 'video_reactions' then 'New video reaction' else 'New video comment' end,
      case when tg_table_name = 'video_reactions' then 'Someone reacted to your video.' else 'Someone commented on your video.' end);
  end if;
  return new;
end;
$$;
drop trigger if exists video_reactions_notify_owner on public.video_reactions;
create trigger video_reactions_notify_owner after insert on public.video_reactions
for each row execute function public.notify_video_engagement();
drop trigger if exists video_comments_notify_owner on public.video_comments;
create trigger video_comments_notify_owner after insert on public.video_comments
for each row execute function public.notify_video_engagement();
