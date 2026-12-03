# NEXORA product baseline

## Six main destinations
- **Pulse:** social feed, posts, stories, profiles, follows and discovery.
- **Stream:** short/long video, creators, playlists, channels, live streaming, analytics and monetization.
- **Connect:** private/group messaging, media/files, voice notes, voice/video calls, channels, meetings and chat games.
- **Lens:** camera, capture, editing, filters, effects and stories.
- **Arcade:** casual games, multiplayer challenges, leaderboards, achievements and rewards.
- **Discover:** Circles, AI Hub, Market, Studio, Events, Pages and Services.

Dedicated areas remain distinct: Circles, AI Hub, Market, Studio, Events, Page, Wallet, My Library, Identity and Control Center.

## Identity
One account owns personal and optional business identities. Switching identity must not require logout. Pages are separate managed objects with granular member roles. Always show the active identity before publishing.

## Wallet and AI boundary
Wallet is available to eligible users and may eventually support funding, transfers, gifts, purchases, subscriptions, earnings, refunds and payouts where permitted. Real money must never be represented by a client-editable balance. Use a regulated provider and trusted server-side ledger. The AI assistant must have no Wallet access, tools, routes or transaction capability.

## Media and communication
Use resumable uploads, object storage, transcoding, adaptive streaming and CDN delivery. Long-form video may exceed two hours. App downloads remain private to the app. Calls require WebRTC infrastructure. E2E encryption must use reviewed protocols and handle multiple devices/recovery.

## Quality
Premium spacious mobile-first interface; 8pt spacing; WCAG AA contrast; 44px minimum touch targets; keyboard/focus support; explicit loading, empty, offline and error states; localization and low-data mode.

## Permanent brand and theme-system rule

NEXORA's brand identity is immutable across all themes, subscriptions, devices and platforms. The launch experience is a brand-owned surface and must never inherit user theme tokens.

### Fixed launch sequence
1. On every cold app launch, show the official NEXORA logo on the approved brand background.
2. Play a restrained, elegant reveal animation (subtle opacity and scale movement; no loud effects).
3. Transition away from the launch surface.
4. Only after that transition, display the signed-in user's selected application theme.

The launch screen must be visually identical for every user on Android and iOS, including users on Default, Go, My Theme or Premium Themes. It must not use the device's system light/dark setting or a user's saved theme.

### Theme catalogue
- **Default Theme:** the standard NEXORA appearance, available to all users.
- **Go Theme:** an exclusive appearance unlocked only while the account has an eligible, server-verified NEXORA Go subscription.
- **My Theme:** optional user-created/personalised appearance. Users can keep the default instead.
- **Premium Themes:** exclusive appearances unlocked only after a verified purchase through NEXORA's digital store.

### Theme scope
Themes may customise application backgrounds and surfaces, accent colours, buttons and selected states, chat appearance, wallpapers and visual decorations, and selected interface animations/effects.

Themes must never alter or replace the official NEXORA logo, permanent brand identity, or fixed opening logo screen. Theme previews and theme-store artwork must not imply that a purchased theme changes these protected brand elements.

### Engineering requirements
- Keep launch-screen colours, logo asset and animation constants outside the user theme token system.
- Load and apply the saved theme only after the launch transition.
- Persist theme choice across app restarts and, when account sync is implemented, across the user's devices.
- Enforce Go subscription and Premium purchase entitlements on the server; a client-side preference alone must never unlock a paid theme.
- Keep the same brand launch sequence on Android and iOS.


## Design personality: mature luxury with modern technology

NEXORA must feel like one coherent, premium ecosystem across Android, iOS and web surfaces.

### Visual direction
- Core palette: deep navy, charcoal and carefully selected neutral surfaces; refined silver and soft white; controlled electric-blue or violet accents.
- Typography: elegant, highly legible type with clear hierarchy and comfortable reading sizes across age groups.
- Layout: spacious, organised and aligned to an 8pt spacing system. Prefer clear sectioning and restrained density over crowded dashboards.
- Icons: consistent professional iconography with a shared stroke, sizing and optical-alignment system.
- Motion: smooth, subtle transitions and feedback; avoid excessive effects and motion that interferes with task completion.
- Accessibility: maintain WCAG AA contrast, scalable text, clear focus/pressed/disabled states and touch targets of at least 44px.
- Dark and light themes are both launch requirements. Dark is the sophisticated default; light is a fully designed first-class theme, not an inverted afterthought.
- Individual destinations may have distinct atmospheres, but must reuse shared design tokens, typography, spacing, component behaviour and iconography.
- Avoid childish cartoon styling, excessive gradients, oversized decorative emoji and flashy screens. Emoji/sticker products may exist as user-selected content, not as the platform's visual language.

### Shared design system
Define reusable tokens for colour, typography, spacing, radii, elevation, icon sizes, motion and component states. Every section must consume the shared tokens. Theme overrides may change permitted surfaces and accents but must preserve contrast, hierarchy, interaction states and brand invariants. Validate representative screens in both dark and light modes.

## Wallet: a community-wide product

The Wallet is a core NEXORA destination available to every registered user, not a creator-only feature. Availability of individual financial operations depends on country, provider support, account verification, risk checks and applicable law.

### Standard-user capabilities (where supported)
- View available balance and recent activity.
- Add money using supported payment methods.
- View complete transaction history and transaction details.
- Send eligible payments and gifts to friends.
- Pay for eligible digital-store products, premium features, subscriptions and services.
- Receive money where supported and where the account is eligible.
- Access confirmations, receipts, refunds/disputes guidance and relevant transaction support.

### Additional eligible creator/business capabilities
- Receive creator earnings or business proceeds where supported.
- View sales, earnings and transaction reports.
- Access eligible payout and settlement workflows.
- Manage relevant business payment records and reconciliation views.

### Wallet information architecture
1. **Overview:** available balance, pending amounts where relevant, and recent activity.
2. **Add Money:** supported funding methods, limits, fees and confirmation.
3. **Send & Gift:** recipient selection, amount/item, review and explicit confirmation.
4. **Digital Store:** browse and purchase eligible digital goods.
5. **Subscriptions:** current plan, benefits, renewal, billing history and cancellation controls.
6. **Transactions:** searchable and filterable payment, funding, refund and payout history.
7. **Creator & Business Earnings:** role/eligibility-gated earnings, sales, reports and payout tools.

### Financial safety requirements
- Never treat a wallet as a mutable client-side database balance. The authoritative balance is derived from a server-controlled, append-only/double-entry ledger design with explicit transaction states.
- Use supported payment providers and country-specific payment rails; verify provider webhooks server-side, authenticate callbacks, enforce idempotency, reconcile settlements and maintain audit trails.
- Require clear pre-transaction review and explicit confirmation; show fees, currency, recipient and total before committing.
- Implement risk controls, velocity/limits, fraud monitoring, account verification where required, refunds/reversals/disputes, secure payout controls and operational reconciliation.
- Do not expose wallet data, routes, tools or transaction actions to the AI assistant. This boundary applies to every identity and role.
- Never imply that a feature is available in a country until its provider, regulatory and operational requirements are met.
- Preserve access to basic communication and essential account functionality regardless of paid plan status.

## Digital Store and premium ecosystem

Create one dedicated Digital Store as the canonical place to discover, preview, buy and manage digital products and optional services. Do not scatter unrelated purchase flows across feature screens; contextual entry points may deep-link to the relevant store product.

The catalogue may include:
- Premium interface themes, with entitlement verified by the server.
- Wallpapers and chat personalisation.
- Profile designs and visual customisation.
- Emoji and sticker collections.
- Additional storage and other clearly described optional services.
- Subscription plans with transparent benefits, billing cadence, renewal and cancellation information.

Store requirements:
- Provide product detail, preview, price/currency, compatibility, entitlement duration, purchase confirmation, receipt/history, restore-purchase and refund/support pathways as applicable.
- Keep purchased entitlements separate from client preference state; verify ownership server-side.
- Distinguish one-time purchases, recurring subscriptions and consumable products clearly.
- Do not paywall basic communication, basic account access or core safety features. Paid plans must add optional value rather than make ordinary users feel forced to subscribe.
- Use the platform's applicable billing rules for digital goods and supported local payment providers where permitted.

## Product acceptance principles
Every major screen and flow must pass these questions before release:
1. Does it look professional and mature?
2. Is it comfortable, legible and easy to use for different age groups and accessibility needs?
3. Does it feel like part of the same high-quality NEXORA ecosystem?

A release review must inspect dark and light themes, loading/empty/error/offline states, keyboard/focus states where applicable, and primary task completion. Measure usability through task-completion rate, time on task, error rate and store/wallet purchase funnel drop-off rather than visual preference alone.
