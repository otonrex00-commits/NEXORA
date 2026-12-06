create index if not exists idx_blocked_users_blocked_user_id on public.blocked_users (blocked_user_id);
create index if not exists idx_crypto_transactions_asset_key on public.crypto_transactions (asset_key);
create index if not exists idx_follow_requests_target_user_id on public.follow_requests (target_user_id);
create index if not exists idx_message_media_views_viewer_user_id on public.message_media_views (viewer_user_id);
create index if not exists idx_restriction_appeals_restriction_id on public.restriction_appeals (restriction_id);
create index if not exists idx_video_reactions_user_id on public.video_reactions (user_id);
