# NEXORA

NEXORA is an Android-first social, communication, creator and business platform. This repository is the independent source of truth for NEXORA; it is separate from TAPNEX and Cloud Inventory.

## Product structure

Six main destinations: **Pulse**, **Stream**, **Connect**, **Lens**, **Arcade** and **Discover**. Dedicated areas include Circles, AI Hub, Market, Studio, Events, Pages, Wallet, My Library, Identity and Control Center.

Design direction: premium, spacious, mobile-first and accessible. Use an 8-point spacing system, WCAG AA contrast, readable type, visible focus states and minimum 44px interactive targets.

## Existing backend

- Supabase project: `wjnhtxzdcsflbnvaihmt` (EU Central / Frankfurt).
- Public URL: `https://wjnhtxzdcsflbnvaihmt.supabase.co`.
- Database foundation: 23 public tables with RLS enabled.
- Edge Function: `nexora-bootstrap` (JWT required; deployed version 2).
- Generated database types: `src/lib/database.types.ts`.

The live schema was provisioned before this repository existed. See [backend state](docs/backend-state.md). Do not treat a schema description as a replayable migration; export and review the complete DDL and policies first.

## Flutter app

The Android-first Flutter package is in `app/`. Install Flutter stable and Android Studio, then run `flutter pub get` and `flutter run` inside that directory. The current app is a navigation shell, not the complete NEXORA feature set.

## Security

- Public clients use only the Supabase publishable key.
- Service-role and provider secrets stay in server-side secret storage.
- Wallet ledger writes require trusted server-side provider verification and idempotency.
- The AI assistant must have no Wallet access, route or transaction capability.
- Use reviewed E2E encryption protocols; do not implement cryptography yourself.
- Never commit secrets, signing keys or real user data.

## Roadmap

See [product requirements](docs/product-requirements.md) and [backend state](docs/backend-state.md). Payments, video hosting/transcoding/CDN, WebRTC, push notifications, email/SMS delivery and AI inference require provider configuration, implementation and testing before production use.
