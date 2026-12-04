-- NEXORA non-custodial crypto wallet foundation.
-- This schema stores public wallet metadata only. Never store seed phrases,
-- private keys, encrypted signing keys, PINs or recovery material here.

create table if not exists public.crypto_wallets (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  wallet_version integer not null default 1 check (wallet_version > 0),
  wallet_type text not null default 'self_custody' check (wallet_type = 'self_custody'),
  label text not null default 'NEXORA Wallet',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (owner_user_id, id)
);

create index if not exists crypto_wallets_owner_idx
  on public.crypto_wallets(owner_user_id);

create table if not exists public.crypto_networks (
  network_key text primary key,
  display_name text not null,
  family text not null check (family in ('evm','solana','tron','bitcoin')),
  environment text not null check (environment in ('testnet','mainnet')),
  chain_reference text not null unique,
  enabled_for_wallet boolean not null default false,
  native_asset_symbol text not null,
  explorer_base_url text,
  created_at timestamptz not null default now()
);

insert into public.crypto_networks
  (network_key,display_name,family,environment,chain_reference,enabled_for_wallet,native_asset_symbol,explorer_base_url)
values
  ('base-sepolia','Base Sepolia','evm','testnet','eip155:84532',true,'ETH','https://sepolia.basescan.org'),
  ('ethereum-sepolia','Ethereum Sepolia','evm','testnet','eip155:11155111',true,'ETH','https://sepolia.etherscan.io'),
  ('polygon-amoy','Polygon Amoy','evm','testnet','eip155:80002',true,'POL','https://amoy.polygonscan.com'),
  ('bsc-testnet','BNB Smart Chain Testnet','evm','testnet','eip155:97',true,'tBNB','https://testnet.bscscan.com'),
  ('solana-devnet','Solana Devnet','solana','testnet','solana:devnet',true,'SOL','https://explorer.solana.com/?cluster=devnet'),
  ('tron-nile','TRON Nile','tron','testnet','tron:nile',true,'tTRX','https://nile.tronscan.org'),
  ('bitcoin-signet','Bitcoin Signet','bitcoin','testnet','bip122:00000008819873e925422c1ff0f99f7c',true,'BTC','https://mempool.space/signet')
on conflict (network_key) do update set
  display_name=excluded.display_name,
  family=excluded.family,
  environment=excluded.environment,
  chain_reference=excluded.chain_reference,
  enabled_for_wallet=true,
  native_asset_symbol=excluded.native_asset_symbol,
  explorer_base_url=excluded.explorer_base_url;

create table if not exists public.crypto_wallet_addresses (
  id uuid primary key default gen_random_uuid(),
  wallet_id uuid not null references public.crypto_wallets(id) on delete cascade,
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  network_key text not null references public.crypto_networks(network_key),
  address text not null,
  derivation_account integer not null default 0 check (derivation_account >= 0),
  derivation_index integer not null default 0 check (derivation_index >= 0),
  address_kind text not null default 'receive',
  created_at timestamptz not null default now(),
  unique (wallet_id, network_key, derivation_account, derivation_index),
  unique (network_key, address),
  foreign key (owner_user_id, wallet_id)
    references public.crypto_wallets(owner_user_id, id) on delete cascade
);

create index if not exists crypto_wallet_addresses_owner_idx
  on public.crypto_wallet_addresses(owner_user_id);

create table if not exists public.crypto_assets (
  asset_key text primary key,
  network_key text not null references public.crypto_networks(network_key),
  symbol text not null,
  display_name text not null,
  asset_type text not null check (asset_type in ('native','token')),
  contract_or_mint text,
  decimals integer not null check (decimals between 0 and 30),
  verified boolean not null default false,
  enabled_for_wallet boolean not null default false,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (network_key, contract_or_mint),
  check ((asset_type='native' and contract_or_mint is null) or
         (asset_type='token' and contract_or_mint is not null))
);

create table if not exists public.crypto_transactions (
  id uuid primary key default gen_random_uuid(),
  wallet_id uuid not null references public.crypto_wallets(id) on delete cascade,
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  network_key text not null references public.crypto_networks(network_key),
  asset_key text not null references public.crypto_assets(asset_key),
  tx_hash text not null,
  direction text not null check (direction in ('incoming','outgoing','self')),
  status text not null check (status in ('detected','pending','confirmed','failed','replaced')),
  amount_base_units numeric(78,0) not null check (amount_base_units >= 0),
  confirmations integer not null default 0 check (confirmations >= 0),
  block_height numeric(78,0),
  observed_at timestamptz not null default now(),
  confirmed_at timestamptz,
  metadata jsonb not null default '{}'::jsonb,
  unique (network_key, tx_hash, asset_key),
  foreign key (owner_user_id, wallet_id)
    references public.crypto_wallets(owner_user_id, id) on delete cascade
);

create index if not exists crypto_transactions_owner_recent_idx
  on public.crypto_transactions(owner_user_id, observed_at desc);
create index if not exists crypto_transactions_wallet_status_idx
  on public.crypto_transactions(wallet_id, status);

alter table public.crypto_wallets enable row level security;
alter table public.crypto_wallet_addresses enable row level security;
alter table public.crypto_networks enable row level security;
alter table public.crypto_assets enable row level security;
alter table public.crypto_transactions enable row level security;

drop policy if exists "Users read own crypto wallets" on public.crypto_wallets;
create policy "Users read own crypto wallets" on public.crypto_wallets
  for select to authenticated using (owner_user_id = (select auth.uid()));
drop policy if exists "Users create own crypto wallet metadata" on public.crypto_wallets;
create policy "Users create own crypto wallet metadata" on public.crypto_wallets
  for insert to authenticated with check (owner_user_id = (select auth.uid()));
drop policy if exists "Users update own crypto wallet metadata" on public.crypto_wallets;
create policy "Users update own crypto wallet metadata" on public.crypto_wallets
  for update to authenticated using (owner_user_id = (select auth.uid()))
  with check (owner_user_id = (select auth.uid()));

drop policy if exists "Users read own crypto addresses" on public.crypto_wallet_addresses;
create policy "Users read own crypto addresses" on public.crypto_wallet_addresses
  for select to authenticated using (owner_user_id = (select auth.uid()));
drop policy if exists "Users add own public crypto addresses" on public.crypto_wallet_addresses;
create policy "Users add own public crypto addresses" on public.crypto_wallet_addresses
  for insert to authenticated with check (owner_user_id = (select auth.uid()));

drop policy if exists "Authenticated users read enabled crypto networks" on public.crypto_networks;
create policy "Authenticated users read enabled crypto networks" on public.crypto_networks
  for select to authenticated using (enabled_for_wallet = true);

drop policy if exists "Authenticated users read enabled verified assets" on public.crypto_assets;
create policy "Authenticated users read enabled verified assets" on public.crypto_assets
  for select to authenticated using (enabled_for_wallet = true and verified = true);

drop policy if exists "Users read own crypto transactions" on public.crypto_transactions;
create policy "Users read own crypto transactions" on public.crypto_transactions
  for select to authenticated using (owner_user_id = (select auth.uid()));

-- No authenticated insert/update/delete policy on transactions or asset/network
-- registries. Trusted indexers populate chain observations with service credentials.
