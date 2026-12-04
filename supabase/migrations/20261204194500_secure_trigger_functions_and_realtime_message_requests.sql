-- Hardens trigger-only functions against direct Data API invocation while preserving trigger execution.
REVOKE ALL ON FUNCTION public.cleanup_blocked_relationships() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.notify_follow_request() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.notify_new_follow() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.notify_post_comment() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.notify_post_reaction() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.notify_video_engagement() FROM PUBLIC, anon, authenticated;

-- Publish message request changes so authenticated clients can subscribe through Supabase Realtime.
ALTER PUBLICATION supabase_realtime ADD TABLE public.message_requests;
