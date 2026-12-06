-- Only conversation members may read media tied to a visible message.
-- Blocked senders' attachments and already-opened view-once media are denied.
create or replace function private.can_access_conversation_media(target_path text)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select case
    when (storage.foldername(target_path))[2] = 'chat'
      and (storage.foldername(target_path))[3] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then
      private.is_conversation_member(((storage.foldername(target_path))[3])::uuid)
      and exists (
        select 1
        from public.messages m
        where m.conversation_id = ((storage.foldername(target_path))[3])::uuid
          and m.media_path = target_path
          and (
            m.sender_user_id = auth.uid()
            or (
              not private.nexora_pair_is_blocked(auth.uid(), m.sender_user_id)
              and (
                not m.view_once
                or not exists (
                  select 1
                  from public.message_media_views v
                  where v.message_id = m.id
                    and v.viewer_user_id = auth.uid()
                )
              )
            )
          )
      )
    else false
  end;
$function$;
