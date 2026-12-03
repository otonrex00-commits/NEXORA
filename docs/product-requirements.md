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
