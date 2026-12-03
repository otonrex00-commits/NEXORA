create unique index if not exists identities_one_per_type_per_owner_idx on public.identities(owner_user_id, identity_type);
