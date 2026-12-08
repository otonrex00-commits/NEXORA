-- Durable per-account video upload throttling.
create table if not exists public.video_upload_reservations (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  file_size_bytes bigint not null check (file_size_bytes > 0),
  created_at timestamptz not null default now()
);
create index if not exists video_upload_reservations_owner_created_idx
  on public.video_upload_reservations(owner_user_id, created_at desc);
alter table public.video_upload_reservations enable row level security;
revoke all on public.video_upload_reservations from anon, authenticated;
grant all on public.video_upload_reservations to service_role;

create or replace function public.reserve_video_upload(
  p_owner_user_id uuid,
  p_file_size_bytes bigint
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_hour_count integer;
  v_day_count integer;
  v_day_bytes bigint;
begin
  if p_owner_user_id is null or p_file_size_bytes is null
     or p_file_size_bytes < 1
     or p_file_size_bytes > 50::bigint * 1024 * 1024 * 1024 then
    raise exception 'Invalid upload reservation';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(p_owner_user_id::text, 741));

  delete from public.video_upload_reservations
  where owner_user_id = p_owner_user_id
    and created_at < now() - interval '30 days';

  select count(*) into v_hour_count
  from public.video_upload_reservations
  where owner_user_id = p_owner_user_id
    and created_at >= now() - interval '1 hour';

  if v_hour_count >= 10 then
    raise exception 'Upload rate limit reached. Try again in an hour.';
  end if;

  select count(*), coalesce(sum(file_size_bytes), 0)
    into v_day_count, v_day_bytes
  from public.video_upload_reservations
  where owner_user_id = p_owner_user_id
    and created_at >= date_trunc('day', now());

  if v_day_count >= 30 then
    raise exception 'Daily upload limit reached. Try again tomorrow.';
  end if;
  if v_day_bytes + p_file_size_bytes > 100::bigint * 1024 * 1024 * 1024 then
    raise exception 'Daily upload size limit reached. Try again tomorrow.';
  end if;

  insert into public.video_upload_reservations(owner_user_id, file_size_bytes)
  values (p_owner_user_id, p_file_size_bytes);
end;
$$;
revoke all on function public.reserve_video_upload(uuid,bigint) from public, anon, authenticated;
grant execute on function public.reserve_video_upload(uuid,bigint) to service_role;
