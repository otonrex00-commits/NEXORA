# NEXORA backend state

Supabase project: `nexora` / `wjnhtxzdcsflbnvaihmt`, region `eu-central-1`, PostgreSQL 17.12, URL `https://wjnhtxzdcsflbnvaihmt.supabase.co`.

The live public schema currently contains 23 RLS-enabled tables: profiles, identities, pages, posts, conversations, conversation_members, messages, wallet_accounts, wallet_transactions, follows, post_comments, post_reactions, stories, story_views, saved_posts, user_blocks, notifications, circles, circle_members, circle_posts, page_members, theme_entitlements and user_preferences.

The live database was created directly before this repository existed. Do not treat this description as a replayable migration. Export and review the complete DDL and policy definitions before creating a migration baseline.

## Edge Function

`nexora-bootstrap` is deployed, active at version 2, and requires a valid JWT. Its source is copied to `supabase/functions/nexora-bootstrap/index.ts`. It validates the caller session, initializes a profile, ensures a personal identity exists, and creates a pending NGN wallet-account placeholder. This placeholder is not money and does not enable payments.

## Security

- Client apps may use only the publishable key.
- Service-role/provider secrets stay server-side.
- Wallet ledger mutations require trusted server-side provider verification and idempotency.
- AI has no Wallet route, API or data permissions.
- Use reviewed E2E encryption protocols; do not invent cryptography.
- Audit each RLS policy for ownership, membership and visibility. RLS enabled is not proof that each policy is correct.
- Payments, video CDN/transcoding, WebRTC, SMS/email, push notifications and AI inference need provider setup and integration tests.
