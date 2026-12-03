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
