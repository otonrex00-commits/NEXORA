-- Capture unique short-form video viewers and provide privacy-safe creator totals.
create table if not exists public.short_video_views (
  short_video_id uuid not null references public.short_video_items(id) on delete cascade,
  viewer_user_id uuid not null references auth.users(id) on delete cascade,
  watched_seconds integer not null default 0 check (watched_seconds >= 0),
  last_position_seconds integer not null default 0 check (last_position_seconds >= 0),
  updated_at timestamptz not null default now(),
  primary key (short_video_id, viewer_user_id)
);
create index if not exists short_video_views_viewer_idx
  on public.short_video_views(viewer_user_id, updated_at desc);
alter table public.short_video_views enable row level security;
revoke all on public.short_video_views from anon;
grant select, insert, update, delete on public.short_video_views to authenticated;

drop policy if exists short_video_views_visible on public.short_video_views;
create policy short_video_views_visible on public.short_video_views
for select to authenticated
using (
  viewer_user_id = (select auth.uid())
  or exists (
    select 1 from public.short_video_items s
    where s.id = short_video_views.short_video_id
      and s.owner_user_id = (select auth.uid())
      and not private.nexora_pair_is_blocked((select auth.uid()), viewer_user_id)
  )
);

drop policy if exists short_video_views_insert_self on public.short_video_views;
create policy short_video_views_insert_self on public.short_video_views
for insert to authenticated
with check (
  viewer_user_id = (select auth.uid())
  and exists (
    select 1 from public.short_video_items s
    where s.id = short_video_views.short_video_id
      and s.status = 'ready'
      and s.owner_user_id <> (select auth.uid())
      and not private.nexora_pair_is_blocked((select auth.uid()), s.owner_user_id)
  )
);

drop policy if exists short_video_views_update_self on public.short_video_views;
create policy short_video_views_update_self on public.short_video_views
for update to authenticated
using (viewer_user_id = (select auth.uid()))
with check (viewer_user_id = (select auth.uid()));

drop policy if exists short_video_views_delete_self on public.short_video_views;
create policy short_video_views_delete_self on public.short_video_views
for delete to authenticated
using (viewer_user_id = (select auth.uid()));

create or replace function public.get_creator_analytics()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  return jsonb_build_object(
    'post_count', (select count(*) from public.posts p where p.author_user_id = v_user_id),
    'follower_count', (select count(*) from public.follows f where f.followed_user_id = v_user_id),
    'following_count', (select count(*) from public.follows f where f.follower_user_id = v_user_id),
    'reaction_count', (
      select count(*) from public.post_reactions r
      join public.posts p on p.id = r.post_id
      where p.author_user_id = v_user_id
    ),
    'comment_count', (
      (select count(*) from public.post_comments c
        join public.posts p on p.id = c.post_id
        where p.author_user_id = v_user_id)
      +
      (select count(*) from public.video_comments c
        where
          (c.video_kind = 'full' and c.video_id in (
            select v.id from public.video_library_items v where v.owner_user_id = v_user_id
          ))
          or
          (c.video_kind = 'short' and c.video_id in (
            select s.id from public.short_video_items s where s.owner_user_id = v_user_id
          ))
      )
    ),
    'video_count', (
      select count(*) from public.video_library_items v
      where v.owner_user_id = v_user_id
    ),
    'short_video_count', (
      select count(*) from public.short_video_items s
      where s.owner_user_id = v_user_id
    ),
    'video_reaction_count', (
      (select count(*) from public.video_reactions r
        join public.video_library_items v on v.id = r.video_id
        where v.owner_user_id = v_user_id and r.user_id <> v_user_id)
      +
      (select count(*) from public.video_engagement e
        join public.short_video_items s on s.id = e.video_id
        where e.video_kind = 'short' and s.owner_user_id = v_user_id
          and e.user_id <> v_user_id)
    ),
    'video_view_count', (
      (select count(*) from public.video_views vv
        join public.video_library_items v on v.id = vv.video_id
        where v.owner_user_id = v_user_id)
      +
      (select count(*) from public.short_video_views svv
        join public.short_video_items s on s.id = svv.short_video_id
        where s.owner_user_id = v_user_id)
    )
  );
end;
$$;
revoke all on function public.get_creator_analytics() from public, anon;
grant execute on function public.get_creator_analytics() to authenticated;
