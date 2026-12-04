-- Cloudflare Stream provider metadata for NEXORA long-form video processing.
alter table public.video_library_items
  add column if not exists cloudflare_stream_uid text unique,
  add column if not exists playback_hls_url text,
  add column if not exists playback_dash_url text,
  add column if not exists thumbnail_url text,
  add column if not exists processing_error text,
  add column if not exists duration_seconds integer,
  add column if not exists processed_at timestamptz;

create table if not exists public.video_stream_uploads (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  video_id uuid not null unique references public.video_library_items(id) on delete cascade,
  provider text not null default 'cloudflare_stream' check (provider='cloudflare_stream'),
  provider_uid text not null unique,
  upload_status text not null default 'created' check (upload_status in ('created','uploading','processing','ready','error','cancelled')),
  upload_expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.video_stream_uploads enable row level security;
drop policy if exists video_stream_uploads_owner_read on public.video_stream_uploads;
create policy video_stream_uploads_owner_read on public.video_stream_uploads
  for select to authenticated using (owner_user_id=(select auth.uid()));
grant select on public.video_stream_uploads to authenticated;
create index if not exists video_stream_uploads_owner_idx on public.video_stream_uploads(owner_user_id,created_at desc);

-- Trusted provider callbacks use the service role to update processing state.
create or replace function private.guard_video_ready_status()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.status = 'ready'
     and (tg_op = 'INSERT' or old.status is distinct from 'ready')
     and coalesce(auth.jwt()->'app_metadata'->>'role','') not in ('admin','service_role') then
    raise exception 'Only an authorized NEXORA admin or trusted media processor can approve video publication';
  end if;
  return new;
end;
$$;
