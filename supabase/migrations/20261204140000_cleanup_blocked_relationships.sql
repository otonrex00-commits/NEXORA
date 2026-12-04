create or replace function public.cleanup_blocked_relationships()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from public.follows
  where (follower_user_id = new.blocker_user_id and followed_user_id = new.blocked_user_id)
     or (follower_user_id = new.blocked_user_id and followed_user_id = new.blocker_user_id);
  delete from public.follow_requests
  where (requester_user_id = new.blocker_user_id and target_user_id = new.blocked_user_id)
     or (requester_user_id = new.blocked_user_id and target_user_id = new.blocker_user_id);
  return new;
end;
$$;
drop trigger if exists blocked_users_cleanup_relationships on public.blocked_users;
create trigger blocked_users_cleanup_relationships
after insert on public.blocked_users
for each row execute function public.cleanup_blocked_relationships();

drop policy if exists messages_select_member on public.messages;
create policy messages_select_member on public.messages
for select to authenticated using (
  exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = messages.conversation_id and cm.user_id = auth.uid()
  )
  and not exists (
    select 1 from public.conversations c
    join public.conversation_members other_member on other_member.conversation_id = c.id
    where c.id = messages.conversation_id
      and c.conversation_type = 'direct'
      and other_member.user_id <> auth.uid()
      and private.nexora_pair_is_blocked(auth.uid(), other_member.user_id)
  )
);
