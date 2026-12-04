# NEXORA video ecosystem implementation status

## Added in this change set

- Dedicated Shorts destination with a direct upload flow for clips up to three minutes / 50 MB.
- Owner-scoped Shorts records with processing state; uploaded media remains private until a trusted processing and moderation pipeline publishes it.
- Independent creator verification request scopes: `shorts` and `videos`.
- Public verification badge projection containing only verified user ID + scope; application evidence and reviewer notes remain private.
- Full-video channel Subscribe / Subscribed controls, per-channel notification preference, and a public aggregate subscriber count that does not expose subscriber identities.
- Separate video subscriber count displayed apart from social followers on profile screens.
- Video visibility choices in the creator upload form.
- A dedicated Downloads library destination with All / Shorts / Videos filters and a persistent local download index.

## Still required before the video products are production-complete

1. Adaptive video transcoding, HLS/DASH packaging, thumbnails, CDN delivery, and playback authorization.
2. A real vertical Shorts player with swipe paging, autoplay/pause lifecycle, reactions, comments, share, follow, captions, audio, and reporting.
3. Full-video watch page with playback controls, speed/quality, captions, chapters, Watch Later, playlists, related videos, comments, and download action.
4. A secure offline download manager that stores media files on-device, validates permission/availability, handles storage limits, and makes the local Downloads library playable. The library UI exists; file downloading/playback is not yet wired.
5. Trusted moderation and admin review workflow to approve/reject verification requests and write public badge rows. Clients cannot approve themselves.
6. Creator Studio analytics, scheduling, monetisation, live streaming, and subscription billing.
7. Integration tests for RLS, video lifecycle, channel subscriptions, verification review, and offline downloads.

## Security notes

- Verification applications are private to the applicant.
- Only the safe badge projection is publicly readable by authenticated users.
- Client users cannot write or update verified badge rows.
- Subscription identities are not exposed for public subscriber counts.
- Uploaded video files are not made publicly readable merely because a creator selects public visibility; a trusted processing/publishing workflow must publish approved playback assets.
