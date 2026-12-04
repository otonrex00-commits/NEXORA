-- Safe public projection of creator verification: exposes only verified scope,
-- never application evidence or reviewer notes.
create table if not exists public.creator_verification_badges (
  user_id uuid not null references auth.users(id) on delete cascade,
  scope text not null check (scope in ('shorts','videos')),
  verified_at timestamptz not null default now(),
  primary key (user_id, scope)
);
alter table public.creator_verification_badges enable row level security;
drop policy if exists creator_verification_badges_public_read on public.creator_verification_badges;
create policy creator_verification_badges_public_read
  on public.creator_verification_badges for select to authenticated using (true);
grant select on public.creator_verification_badges to authenticated;
-- No client insert/update/delete grants. A trusted review workflow must write badges.
