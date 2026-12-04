create table if not exists public.video_channel_subscriber_counts (
  channel_id uuid primary key references public.video_channels(id) on delete cascade,
  subscriber_count bigint not null default 0 check (subscriber_count >= 0),
  updated_at timestamptz not null default now()
);
alter table public.video_channel_subscriber_counts enable row level security;
drop policy if exists video_channel_subscriber_counts_public_read on public.video_channel_subscriber_counts;
create policy video_channel_subscriber_counts_public_read
  on public.video_channel_subscriber_counts for select to authenticated using (true);
grant select on public.video_channel_subscriber_counts to authenticated;

insert into public.video_channel_subscriber_counts(channel_id, subscriber_count)
select c.id, count(s.id)
from public.video_channels c
left join public.video_channel_subscriptions s on s.channel_id = c.id
group by c.id
on conflict (channel_id) do update
set subscriber_count = excluded.subscriber_count, updated_at = now();

create or replace function private.refresh_video_channel_subscriber_count()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_channel uuid;
begin
  target_channel := coalesce(new.channel_id, old.channel_id);
  insert into public.video_channel_subscriber_counts(channel_id, subscriber_count, updated_at)
  select target_channel, count(*), now()
  from public.video_channel_subscriptions
  where channel_id = target_channel
  on conflict (channel_id) do update
  set subscriber_count = excluded.subscriber_count, updated_at = now();
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;
revoke all on function private.refresh_video_channel_subscriber_count() from public, anon, authenticated;
drop trigger if exists refresh_video_channel_subscriber_count on public.video_channel_subscriptions;
create trigger refresh_video_channel_subscriber_count
after insert or delete on public.video_channel_subscriptions
for each row execute function private.refresh_video_channel_subscriber_count();
