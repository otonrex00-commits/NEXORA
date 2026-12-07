# Nexora Connect — Scalability Readiness Plan

## Purpose

Prepare the existing Nexora Connect architecture for international growth while preserving the current product, security model, and release discipline. This document is an engineering plan, not a claim that the system has been load-tested or is currently capable of serving millions of concurrent users.

## Current architecture baseline

- **Flutter clients:** Android, iOS, and web.
- **Supabase:** primary system of record for authentication, Postgres data, row-level security, and realtime features.
- **Supabase Edge Functions:** trusted server-side workflows and integrations.
- **Mux:** direct video upload, asset processing, and video delivery.
- **Cloudflare:** retain as an optional edge/security layer where a concrete use case is configured and measured; do not duplicate Supabase or Mux responsibilities.
- **Payments:** integrate payment providers through server-side, verified workflows. Do not treat a client-side wallet balance as authoritative.

Keep one primary relational database initially. Split services or introduce another database only when measured load, isolation, compliance, or operational needs justify the added complexity.

## Findings from the current hardening branch

1. The current hardening PR adds foreign-key indexes, RLS policy optimizations, private media access rules, and anonymous-access restrictions. These are useful foundations, but they do not replace workload-specific query plans or load tests.
2. The video-upload Edge Function currently accepts a declared file size up to 50 GB and creates a Mux direct-upload URL. Confirm Mux account limits, actual upload behavior, quotas, and abuse controls before treating that declared ceiling as supported capacity.
3. The video-upload function now rejects browser requests unless their exact Origin is listed in the server-side `NEXORA_WEB_ORIGINS` comma-separated allowlist. It echoes only the validated origin in CORS responses and passes that exact origin to Mux for browser direct uploads. Native clients without an Origin header remain supported and still require a valid Supabase bearer token. Configure the production and staging origins as Supabase Edge Function secrets before enabling browser uploads; an unset allowlist intentionally denies browser-originated uploads.
4. Mux assets are configured for signed playback. Preserve server-authorized playback-token issuance and never expose Mux signing secrets in a client app.
5. The bootstrap Edge Function uses the service-role key only after validating the caller's Supabase session. Keep every service-role operation narrowly scoped to the authenticated user's ID and never expose the service-role key to clients.
6. The current CI run associated with the hardening commit is successful for the configured checks. CI builds and widget tests do not establish real-device reliability or production-scale capacity.

## Additional query and realtime findings

A focused read of the Flutter query paths found several bounded reads and a few paths that need redesign before high-volume use:

- Pulse feed reads cap public and follower post queries at 40 each, then merge in memory and retain 40. Story reads cap at 30. These are bounded, but there is no cursor-based next-page flow in this screen yet.
- Stream video reads cap each visibility query at 40. The current follow list is fetched without a limit and is then used in an `IN` filter; this needs a bounded/follow-graph-aware query strategy as account graphs grow.
- Conversation inbox reads cap at 50. The live message stream is ordered but has no visible history window or cursor boundary, so a long-lived conversation can grow the realtime payload and client memory without bound.
- Comment streams are also ordered without a visible limit or pagination boundary.
- Message reactions and read receipts are fetched from nested per-message `FutureBuilder` queries, creating an N+1 request pattern as message history grows.
- Conversation member lookup and post-comment count reads are not visibly bounded in the inspected paths.

Do not add a superficial `.limit()` to a live message stream as the final fix: implement an initial newest-message page, cursor-based older-history loading, and a realtime subscription that only merges new/changed rows into the bounded in-memory window. Batch reaction/receipt reads per visible message page. Apply the same cursor approach to comments and feed continuation.

## Architecture rules

- Supabase Postgres remains the source of truth for users, identities, relationships, posts, messages, entitlements, and wallet ledger records.
- Store large media in object/video services, not as database blobs. Store metadata, ownership, visibility, processing state, and provider IDs in Postgres.
- Treat all client input as untrusted. Enforce authorization, request validation, quotas, and idempotency on the server.
- Use cursor/keyset pagination for feeds, comments, messages, and activity lists. Avoid unbounded queries and offset pagination on large/high-churn datasets.
- Add indexes based on actual query predicates, joins, sort order, and measured query plans; avoid speculative indexes that increase write cost.
- Use background jobs/webhooks for slow work. Webhook handlers must verify signatures, be idempotent, tolerate retries, and record failures for replay.
- Use rate limits and abuse controls for sign-in, OTP, search, messaging, uploads, comments, reactions, and payment actions.
- Use explicit timeouts, bounded retries with jitter, and circuit-breaking/fallback behavior for external services.
- Keep financial operations ledger-based and transactional. Never update balances as an isolated client-side value.
- Use secrets management and rotation. Keep provider secrets and service-role credentials server-side.
- Define backup, restore, retention, and incident-response procedures before scaling critical user data.

## Phased implementation

### Phase 0 — Finish current release hardening

- Complete PR #7 review and keep it unmerged until checks are reviewed.
- Re-run database security/performance advisors and verify migration state.
- Verify the Mux webhook using a real signed event and confirm duplicate delivery is safe.
- Complete authenticated end-to-end tests for sign-in, upload/playback, chat media, stories, and wallet flows.
- Run physical-device smoke tests on iOS and Android.
- Track the Free-plan leaked-password-protection limitation honestly; do not mark it enabled.

### Phase 1 — Establish measurable baselines

- Capture slow-query samples and query plans for home feed, shorts feed, profile, chat inbox, message history, search, and notifications.
- Measure p50/p95/p99 API latency, database CPU/connections, Edge Function errors and duration, realtime connections, storage growth, video upload completion, and playback startup.
- Add structured request IDs and safe logs; never log passwords, tokens, signed URLs, or payment secrets.
- Establish dashboards and alert thresholds before increasing traffic.

### Phase 2 — Prepare application paths for growth

- Verify cursor pagination and bounded result sizes across every feed and message list. Prioritize the unbounded message/comment realtime streams, unbounded follow-list reads, and per-message reaction/receipt N+1 reads identified above.
- Add server-side rate limits, per-user upload quotas, storage limits, and abuse controls. The upload endpoint still needs a durable quota/rate-limit implementation before public launch; CORS is not an abuse-control mechanism.
- Add idempotency keys to payments, wallet ledger mutations, and retryable creation workflows.
- Add webhook event deduplication, replay visibility, and dead-letter handling.
- Review hot tables for index coverage, table growth, retention, and archival needs.
- Add caching only for data with explicit freshness and invalidation rules.

### Phase 3 — Scale infrastructure from evidence

- Increase Supabase database/compute capacity when observed CPU, memory, connection, or latency thresholds require it.
- Use connection pooling and carefully bounded concurrency for server workloads.
- Use read replicas or partitioning only after query and workload analysis demonstrates the need and the chosen plan supports them.
- Use Cloudflare caching for safe public/static content and edge protection; do not cache private or user-specific responses without a correct cache key and privacy review.
- Keep Mux responsible for video processing and delivery; assess regional delivery and costs from measured viewer geography.
- Separate high-volume services only when independent scaling, reliability, or compliance justifies it.

### Phase 4 — Prove scale before claiming it

- Create staged load tests with realistic read/write mixes and ramp traffic gradually.
- Test feed reads, concurrent messaging, upload creation, webhook bursts, and authentication separately.
- Test failure modes: provider timeout, webhook retry, database saturation, network loss, and partial service outage.
- Define service-level objectives and capacity limits from test results.
- Do not claim support for a particular number of users until representative load tests and operational monitoring support that claim.

## Release gates

- No unresolved critical/high security findings.
- No anonymous access to private user data or media.
- Verified webhook signatures and idempotent event handling.
- Payment and wallet actions are server-authoritative and auditable.
- Physical-device end-to-end tests pass on supported platforms.
- Backups and restore procedure are tested.
- Performance baselines, alerts, and a rollback plan exist.

## Non-goals for this stage

- No second primary database.
- No microservices rewrite.
- No premature multi-region database deployment.
- No new product features.
- No production deployment or PR merge as part of this planning change.
