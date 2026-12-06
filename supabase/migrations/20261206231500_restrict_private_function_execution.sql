-- Private helper functions must not inherit EXECUTE from PUBLIC.
revoke execute on all functions in schema private from public, anon;

-- Explicitly grant only the private helpers used by authenticated RLS/storage policies.
grant execute on function private.can_access_conversation_media(text) to authenticated;
grant execute on function private.nexora_accepts_message_requests(uuid) to authenticated;
grant execute on function private.nexora_pair_is_blocked(uuid, uuid) to authenticated;
