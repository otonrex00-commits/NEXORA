# NEXORA Crypto Wallet — Security Architecture Decision

Status: approved for testnet foundation only
Scope: Flutter client + Supabase metadata/indexing
Custody: non-custodial
Mainnet: disabled

## Decisions

- The user controls the recovery phrase and all signing keys.
- Generate entropy and mnemonic locally using a maintained, independently reviewed wallet/key-management SDK. Do not implement BIP-39, elliptic-curve cryptography, transaction signing or mnemonic handling from scratch.
- Show the recovery phrase only during wallet creation/recovery. Require explicit confirmation of selected words before marking backup complete.
- Never send mnemonic, seed, private key, PIN or signing material to Supabase, analytics, crash reporting, logs, clipboard telemetry or support tools.
- Persist the wallet secret only as authenticated encrypted data protected by platform key storage (iOS Keychain/Secure Enclave-backed key where supported; Android Keystore-backed wrapping key). Verify backup and restore behavior separately on both platforms.
- Signing occurs on-device after showing chain, recipient, asset, amount, fee and decoded transaction intent. Never sign opaque/unreviewed transactions silently.
- Supabase stores public wallet IDs, public addresses, verified asset/network metadata and indexed transaction observations only.
- Testnet and mainnet configurations must be separate types/configuration sets. The testnet build must reject mainnet chain identifiers and mainnet broadcast endpoints.

## Network test matrix

| Family | Test network | Native fee asset | Test scope |
|---|---|---|---|
| EVM | Base Sepolia | ETH | Address derivation, RPC chain ID, native transfer |
| EVM | Ethereum Sepolia | ETH | Address derivation, nonce/fee handling, transfer |
| EVM | Polygon Amoy | POL | Address derivation, fee asset handling |
| EVM | BNB Smart Chain Testnet | tBNB | Address derivation, chain ID validation |
| Solana | Devnet | SOL | Ed25519 address derivation, recent blockhash, transfer |
| TRON | Nile | tTRX | Base58Check address, bandwidth/energy and transfer |
| Bitcoin | Signet | BTC | Native SegWit receive address, UTXO selection, fee estimation |

Bitcoin is a separate chain adapter, not an EVM token. Wrapped BTC must never be labelled as native BTC.

## Asset registry policy

- Native assets are network-specific.
- USDC and USDT must be added only after verifying the exact official test token mint/contract for each test network.
- Store contract/mint, decimals, issuer/source, network, verification timestamp and source reference.
- Never resolve tokens from ticker/name alone.
- POL and TRX are shown as fee assets when needed even though they are not primary portfolio assets.
- Test token balances are labelled as test assets and have no fiat valuation.

## Transaction lifecycle

1. Derive a public address locally.
2. Save only the public address and derivation metadata to the user's own Supabase wallet record.
3. Indexer observes chain events and verifies network, token contract/mint, destination and amount.
4. Record detected/pending status; wait for chain-specific confirmation/finality policy.
5. Refresh balance from the chain/indexer; never treat a pending transfer as spendable.
6. For sends, construct transaction locally, show a decoded confirmation screen, sign locally and broadcast.
7. Reconcile replacement, failure, reorg and duplicate webhook/indexer events idempotently.

## Required security gates before enabling wallet creation

- Select and pin an audited wallet SDK with active maintenance and platform support.
- Review licenses, dependency tree, cryptographic implementation, security history and external audits.
- Verify BIP-39 vectors and derivation/address vectors for EVM, Solana, TRON and Bitcoin.
- Test phrase creation, confirmation, app restart, device migration, restore and wrong-phrase handling.
- Verify no secrets enter logs, analytics, Supabase, crash reports or clipboard history.
- Threat-model rooted/jailbroken devices, malicious overlays, clipboard leakage, screenshots, backup extraction and compromised RPC responses.
- Independent security review of signing and transaction decoding.
- Testnet end-to-end receive/send and chain reorg/finality tests.
- Explicitly gate mainnet behind a separate release configuration and approval.

## Current implementation

- Supabase schema contains public metadata tables and owner-scoped RLS.
- Testnet registry contains Base Sepolia, Ethereum Sepolia, Polygon Amoy, BSC Testnet, Solana Devnet, TRON Nile and Bitcoin Signet.
- Flutter has a testnet-only informational screen linked from the existing Wallet.
- No key generation, mnemonic display, address derivation, signing, broadcast, deposits or mainnet endpoints are enabled yet.
- No token contracts are seeded until each test asset is verified.
