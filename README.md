# NEXORA

NEXORA is a cross-platform social, communication, creator and business platform. This repository is the independent source of truth for NEXORA; it is separate from TAPNEX and Cloud Inventory.

## Product structure

Six main destinations: **Pulse**, **Stream**, **Connect**, **Lens**, **Arcade** and **Discover**. Dedicated areas include Circles, AI Hub, Market, Studio, Events, Pages, Wallet, My Library, Identity and Control Center.

Design direction: premium, spacious, mobile-first and accessible. Use an 8-point spacing system, WCAG AA contrast, readable type, visible focus states and minimum 44px interactive targets.

## Backend

- Supabase project: `wjnhtxzdcsflbnvaihmt` (EU Central / Frankfurt).
- Public URL: `https://wjnhtxzdcsflbnvaihmt.supabase.co`.
- 36 public tables currently have RLS enabled.
- Additive migrations are tracked in `supabase/migrations/` and the Supabase migration ledger.
- Edge Function: `nexora-bootstrap` (JWT required; deployed version 2).
- Generated database types: `src/lib/database.types.ts`.

The original 23-table schema was provisioned before this repository existed. Its complete baseline export still needs review. See [backend state](docs/backend-state.md). Do not reset or replay the live database to reconstruct that original schema.

## Flutter app

The Android and iOS Flutter package is in `app/`. GitHub Actions builds an Android release APK and an iOS simulator build, with analysis and widget tests.

Implemented foundations include:
- Phone/password authentication screens, SMS verification flow and searchable country calling-code selection.
- Profile onboarding with unique username and display name.
- Pulse public feed, text and photo posts, reactions, comments, follow actions and 24-hour photo stories with view tracking.
- Connect direct and group conversations, realtime text messages, photo/video/file attachments, voice notes, message reactions and read receipts.
- Discover public Circles, create a Circle and join public Circles.
- Pulse follow/unfollow actions.
- Connect group conversation creation by NEXORA username.
- Lens camera/gallery capture, private image/video uploads and private media library.
- Arcade local two-player Tic-Tac-Toe.
- Stream public-ready video listing, private video uploads, creator channel creation and channel assignment (processing/transcoding/playback not yet connected).
- Personal and Business identity switching, plus Page creation.
- Notifications inbox with read state.
- Wallet account status and posted-transaction read-only overview.
- Six destination areas with dedicated feature entry points.

These are partial implementations, not the complete NEXORA product. Advanced Lens editing/effects, additional Arcade game engines and online multiplayer, long-form media upload/transcoding/adaptive playback/CDN, calls/WebRTC, channel/meeting workflows, AI inference and floating assistant, wallet provider integration, full privacy/moderation flows, push delivery and production recovery remain incomplete or require external providers. Do not treat a navigation card or database table as a finished feature.

## Security

- Public clients use only the Supabase publishable key.
- Service-role and provider secrets stay in server-side secret storage.
- Wallet ledger writes require trusted server-side provider verification and idempotency. The app does not simulate money or permit client-side ledger writes.
- The AI assistant must have no Wallet access, route or transaction capability. The assistant preferences schema rejects the `wallet` permission.
- Use reviewed E2E encryption protocols; do not implement cryptography yourself.
- Never commit secrets, signing keys or real user data.

## Build and release constraints

- Android APKs can be produced by the CI workflow.
- iOS simulator builds do not create an installable signed iPhone IPA. Real-device distribution requires Apple signing credentials and a suitable Apple Developer account.
- SMS delivery requires a configured Supabase phone provider.
- Payments, video hosting/transcoding/CDN, WebRTC, push notifications, email/SMS delivery and AI inference require provider configuration, implementation and integration testing.

See [product requirements](docs/product-requirements.md) and [backend state](docs/backend-state.md).
