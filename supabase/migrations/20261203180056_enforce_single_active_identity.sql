create unique index if not exists identities_one_active_per_owner_idx on public.identities(owner_user_id) where is_active = true;
