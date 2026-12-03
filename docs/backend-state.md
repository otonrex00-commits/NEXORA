# NEXORA backend state

Supabase project: `nexora` / `wjnhtxzdcsflbnvaihmt`, region `eu-central-1`, PostgreSQL 17.12, URL `https://wjnhtxzdcsflbnvaihmt.supabase.co`.

## Database

The live public schema currently contains 36 tables, all with RLS enabled.

Core identity and social: `profiles`, `identities`, `pages`, `posts`, `follows`, `post_comments`, `post_reactions`, `stories`, `story_views`, `saved_posts`, `user_blocks`, `notifications`, `page_members`, `theme_entitlements`, `user_preferences`.

Messaging and communities: `conversations`, `conversation_members`, `messages`, `circles`, `circle_members`, `circle_posts`.

Wallet foundation: `wallet_accounts`, `wallet_transactions`. These tables are not a payment integration; no real funds can be credited or moved by the client.

Media, video and live: `media_assets`, `video_channels`, `video_playlists`, `video_library_items`, `video_views`, `live_sessions`.

Calls and events: `call_sessions`, `call_participants`, `events`, `event_attendees`.

Safety, devices and assistant settings: `content_reports`, `user_devices`, `assistant_preferences`.

Applied additive migrations are tracked in Supabase and in `supabase/migrations/`:
- `20261203175658_expand_media_calls_events_safety_and_assistant`
- `20261203175728_restrict_call_participant_invites`
- `20261203175753_tighten_membership_and_content_visibility_rls`
- `20261203175950_allow_private_circle_membership_visibility`
- `20261203180056_enforce_single_active_identity`
- `20261203180147_move_circle_membership_helper_to_private_schema`
- `20261203180259_limit_account_to_personal_and_business_identities`
- `20261203180356_enforce_post_visibility_on_interactions`
- `20261203180519_allow_page_members_to_view_managed_pages`
- `20261203180613_constrain_interaction_updates_to_visible_posts`
- `20261203180732_link_posts_to_public_profiles`
- `20261203180749_enable_realtime_for_messages_and_comments`

The original 23-table schema predates the repository and still needs a carefully reviewed baseline export of its full DDL, indexes, triggers, grants and policies. Do not reset or replay the live database to reconstruct it.

## Edge Function

`nexora-bootstrap` is deployed, active at version 2, and requires a valid JWT. Its source is copied to `supabase/functions/nexora-bootstrap/index.ts`. It validates the caller session, initializes a profile, ensures a personal identity exists, and creates a pending NGN wallet-account placeholder. This placeholder is not money and does not enable payments.

## Security

- Security advisor currently reports no security lints.
- All 36 public tables have RLS enabled; every policy still requires functional tests with multiple accounts.
- Call invitations are restricted to the session creator.
- Conversation members can view the roster only for conversations they belong to, through a private security-definer membership check.
- Private chat attachments are readable only by the uploader or members of the specific conversation; attachment paths are checked against the conversation membership helper.
- Message and Circle-post access checks are correlated to the specific conversation or Circle; comments and reactions inherit post visibility.
- Group creators can remove non-owner members; non-owner members can leave groups. The creator cannot accidentally remove themselves and orphan group ownership.
- Connect supports private photo/video attachments and voice-note uploads; image previews are rendered in chat and video/audio files open through the device media handler. Voice notes use temporary local files and private object storage.
- Private Circles are visible to their members through a restricted security-definer membership check.
- A partial unique index enforces at most one active identity per account.
- Assistant preferences have a database constraint that rejects the `wallet` permission. The assistant must also be denied Wallet routes, data access and action APIs in application architecture.
- Client apps may use only the publishable key.
- Service-role/provider secrets stay server-side.
- Wallet ledger mutations require trusted server-side provider verification, reconciliation and idempotency.
- Use reviewed E2E encryption protocols; do not invent cryptography.
- Payments, video CDN/transcoding, WebRTC, SMS/email, push notifications and AI inference need provider setup and integration tests.

- `20261203181252_create_private_nexora_media_storage`
- `20261203181510_index_uncovered_foreign_keys`
- `20261203181842_allow_message_sender_edit_delete`
- `20261203182044_allow_conversation_members_to_view_shared_roster`
- `20261203182108_harden_conversation_membership_helper_search_path`
- `20261203182203_allow_conversation_members_to_read_shared_attachments`
- `20261203183500_allow_safe_group_member_removal_and_leave`


## Wallet and digital commerce implementation boundary

The Wallet is a community-wide destination for all registered users. Standard accounts should be able to view balances/history and, where country/provider eligibility permits, fund wallets, send eligible payments or gifts, purchase digital goods/subscriptions, and receive money. Creator/business earnings, sales reports and payouts are additional eligibility-gated capabilities, not the definition of Wallet access.

The current `wallet_accounts` and `wallet_transactions` tables are only a foundation. A pending NGN account created by `nexora-bootstrap` is a placeholder, not stored value and not proof that funding, transfers, purchases or withdrawals work. Before enabling real money, implement and independently review the server-side ledger model, provider payment intents/webhooks, idempotency, settlement reconciliation, limits, risk controls, refunds/reversals, audit trails and country-specific compliance. No client may write authoritative balances or ledger entries.

The Digital Store should become the canonical catalogue and entitlement-management surface for themes, wallpapers, profile designs, emoji/sticker collections, chat personalisation, optional storage/services and subscriptions. Purchases must create server-verified entitlements; a client preference must not unlock paid products. Follow applicable Apple/Google billing rules for digital goods and supported local payment rails where allowed. Core messaging and basic account access remain available without a paid plan.

The AI assistant must remain technically isolated from Wallet balances, transaction history, payment routes, purchase actions and payout operations for every user role.

## Design system implementation boundary

The product baseline now requires mature-luxury visual language, deep navy/charcoal and refined neutral surfaces, silver/soft-white typography, restrained electric-blue/violet accents, consistent professional icons, restrained motion and spacious 8pt-grid layouts. Both dark and light themes are launch requirements; dark is the default and light must be designed as a first-class experience. Shared tokens and component states must be used across all destinations. Maintain WCAG AA contrast, readable type, 44px touch targets and explicit loading/empty/error/offline states. The fixed launch logo/animation remains outside user theme tokens.

These are product requirements, not claims that payment-provider, store, ledger, entitlement or full design-system integrations are already complete.


## Wallet and Digital Store foundation (2026-12-03)

Migration `20261203220000_wallet_ledger_and_digital_store.sql` is applied to the hosted database and committed in the repository.

- `wallet_ledger_entries` is an append-only read model with client SELECT restricted to the wallet owner; client INSERT/UPDATE/DELETE are revoked.
- Existing posted legacy wallet transactions were backfilled idempotently into ledger entries. Pending/failed/reversed transactions were not treated as spendable funds.
- `wallet_account_balances` is a security-invoker view deriving the displayed balance from ledger entries, not from client-side arithmetic over a limited transaction list.
- `store_products` is the central catalogue with category, entitlement key, optional price/currency, billing type and explicit purchase-enabled flag. Eight initial catalogue records are seeded, with purchases disabled and no price configured.
- `store_orders` and `store_entitlements` are server-created records. Users can read only their own orders and entitlements; clients cannot create orders or grant entitlements.
- The current catalogue includes themes, wallpapers, profile designs, emoji/sticker collections, chat personalisation and optional storage.
- Security Advisor returned no lints after the migration.

The Flutter Wallet now reads its balance from `wallet_account_balances`, shows transaction history, exposes community-wide Wallet areas, and links to the Digital Store. The Digital Store reads the central catalogue and the signed-in user's purchase history. The current UI explicitly marks purchasing and payment actions as unavailable until a provider, pricing, verified webhooks, order creation, refunds/reconciliation and country eligibility checks are implemented. This is a safe product foundation, not a live payment service or a double-entry accounting system.

The shared Flutter design tokens now define the navy/charcoal, silver/soft-white and restrained blue/violet palette, spacing, radii and motion. The theme controller supports a persisted dark default and a first-class light mode across the app, with optional My Theme accent customisation. The fixed brand launch surface remains independent of user theme state. The Digital Store is reachable from the main menu, Wallet and Theme settings.


## Social, messaging and creator improvements (2026-12-03)

- Pulse supports photo attachments on public posts and 24-hour photo stories. Story views are recorded for the signed-in viewer. Story and post media are stored in the private `nexora-media` bucket and rendered through short-lived signed URLs.
- Connect now has a server-backed message reaction model (`message_reactions`) and per-recipient read receipt model (`message_receipts`). Both tables have RLS; users can react and acknowledge messages only inside conversations they belong to. Message receipts are generated when the conversation timeline is displayed.
- Stream creator studio supports creating private creator channels and assigning new video uploads to a channel. Uploads remain private and marked processing until transcoding, moderation, adaptive playback and CDN delivery are connected.
- Live streaming and voice/video calls are still not production-operational. Their database records do not provide media transport. A production release requires an SFU/WebRTC provider or managed media server, TURN infrastructure, signaling, device permissions, push/call wake-up, abuse controls, call quality telemetry and integration tests.

- Follow-up hardening: chat reaction and read-receipt suspension policies are RESTRICTIVE (not permissive), so suspension checks are ANDed with conversation-membership/ownership policies. Added a user-side reaction index.
