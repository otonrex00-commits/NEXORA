-- NEXORA wallet ledger read model and digital store foundation.
-- Provider settlement and order creation remain server-only until a provider is configured.
create table if not exists public.wallet_ledger_entries (
  id uuid primary key default gen_random_uuid(),
  wallet_account_id uuid not null references public.wallet_accounts(id) on delete restrict,
  wallet_transaction_id uuid references public.wallet_transactions(id) on delete restrict,
  entry_type text not null check (entry_type in ('credit','debit')),
  amount_minor bigint not null check (amount_minor > 0),
  currency char(3) not null,
  description text,
  created_at timestamptz not null default now(),
  unique (wallet_transaction_id)
);
create index if not exists wallet_ledger_entries_account_created_idx
  on public.wallet_ledger_entries(wallet_account_id, created_at desc);
alter table public.wallet_ledger_entries enable row level security;
revoke all on public.wallet_ledger_entries from anon, authenticated;
grant select on public.wallet_ledger_entries to authenticated;
create policy wallet_ledger_read_own on public.wallet_ledger_entries
  for select to authenticated
  using (exists (
    select 1 from public.wallet_accounts a
    where a.id = wallet_ledger_entries.wallet_account_id
      and a.owner_user_id = (select auth.uid())
  ));

insert into public.wallet_ledger_entries
  (wallet_account_id, wallet_transaction_id, entry_type, amount_minor, currency, description, created_at)
select t.wallet_account_id, t.id,
  case when t.transaction_type in ('deposit','transfer_in','refund') then 'credit' else 'debit' end,
  t.amount_minor, t.currency,
  'Opening ledger migration: ' || t.transaction_type,
  t.created_at
from public.wallet_transactions t
where t.status = 'posted'
on conflict (wallet_transaction_id) do nothing;

create or replace view public.wallet_account_balances
with (security_invoker = true)
as
select a.id as wallet_account_id, a.owner_user_id, a.currency, a.status,
  coalesce(sum(case when e.entry_type = 'credit' then e.amount_minor else -e.amount_minor end), 0)::bigint as balance_minor
from public.wallet_accounts a
left join public.wallet_ledger_entries e on e.wallet_account_id = a.id
group by a.id, a.owner_user_id, a.currency, a.status;
grant select on public.wallet_account_balances to authenticated;

create table if not exists public.store_products (
  id uuid primary key default gen_random_uuid(),
  product_key text not null unique,
  name text not null check (char_length(name) between 2 and 100),
  description text not null default '',
  category text not null check (category in ('theme','wallpaper','profile_design','emoji_pack','sticker_pack','chat_personalisation','storage','subscription','service')),
  entitlement_key text,
  price_minor bigint check (price_minor is null or price_minor >= 0),
  currency char(3),
  billing_type text not null default 'one_time' check (billing_type in ('one_time','recurring','consumable')),
  is_active boolean not null default true,
  purchase_enabled boolean not null default false,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((price_minor is null and currency is null) or (price_minor is not null and currency is not null))
);
alter table public.store_products enable row level security;
revoke all on public.store_products from anon, authenticated;
grant select on public.store_products to authenticated;
create policy store_products_read_active on public.store_products
  for select to authenticated using (is_active = true);

insert into public.store_products
  (product_key,name,description,category,entitlement_key,billing_type,purchase_enabled,metadata)
values
  ('theme-obsidian','Obsidian Theme','A deep charcoal interface with refined silver surfaces.','theme','theme:obsidian','one_time',false,'{"preview":"dark"}'::jsonb),
  ('theme-argent','Argent Theme','A soft, silver-led light interface with restrained blue accents.','theme','theme:argent','one_time',false,'{"preview":"light"}'::jsonb),
  ('wallpaper-architecture','Architectural Forms','A curated abstract wallpaper collection.','wallpaper','wallpaper:architecture','one_time',false,'{}'::jsonb),
  ('profile-signature','Signature Profile','A refined profile presentation design.','profile_design','profile:signature','one_time',false,'{}'::jsonb),
  ('emoji-essential','Essential Symbols','A considered set of expressive symbols.','emoji_pack','emoji:essential','one_time',false,'{}'::jsonb),
  ('sticker-editorial','Editorial Stickers','A premium sticker collection.','sticker_pack','stickers:editorial','one_time',false,'{}'::jsonb),
  ('chat-atmosphere','Chat Atmosphere','Additional conversation appearance options.','chat_personalisation','chat:atmosphere','one_time',false,'{}'::jsonb),
  ('storage-plus','Additional Storage','Optional storage expansion, subject to availability.','storage','storage:plus','one_time',false,'{}'::jsonb)
on conflict (product_key) do update set
  name = excluded.name, description = excluded.description,
  category = excluded.category, entitlement_key = excluded.entitlement_key,
  billing_type = excluded.billing_type, metadata = excluded.metadata;

create table if not exists public.store_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  product_id uuid not null references public.store_products(id) on delete restrict,
  amount_minor bigint not null check (amount_minor >= 0),
  currency char(3) not null,
  status text not null check (status in ('created','pending','paid','failed','refunded','cancelled')),
  provider text,
  provider_reference text unique,
  idempotency_key text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, idempotency_key)
);
alter table public.store_orders enable row level security;
revoke all on public.store_orders from anon, authenticated;
grant select on public.store_orders to authenticated;
create policy store_orders_read_own on public.store_orders
  for select to authenticated using (user_id = (select auth.uid()));

create table if not exists public.store_entitlements (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  product_id uuid not null references public.store_products(id) on delete restrict,
  order_id uuid references public.store_orders(id) on delete restrict,
  entitlement_key text not null,
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at)
);
create index if not exists store_entitlements_user_key_idx
  on public.store_entitlements(user_id, entitlement_key, starts_at, ends_at)
  where revoked_at is null;
alter table public.store_entitlements enable row level security;
revoke all on public.store_entitlements from anon, authenticated;
grant select on public.store_entitlements to authenticated;
create policy store_entitlements_read_own on public.store_entitlements
  for select to authenticated using (user_id = (select auth.uid()));
