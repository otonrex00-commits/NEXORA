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
