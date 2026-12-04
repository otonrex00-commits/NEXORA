create or replace function private.cancel_dm_request(p_request_id uuid)
returns boolean
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
begin
  update public.message_requests
     set status = 'cancelled', resolved_at = now()
   where id = p_request_id
     and requester_user_id = auth.uid()
     and status = 'pending';
  if not found then
    raise exception 'Request not found or no longer pending.';
  end if;
  return true;
end;
$$;

create or replace function public.cancel_dm_request(p_request_id uuid)
returns boolean
language sql
security invoker
set search_path = pg_catalog, public, private
as $$ select private.cancel_dm_request(p_request_id); $$;

revoke all on function private.cancel_dm_request(uuid) from public, anon;
grant execute on function private.cancel_dm_request(uuid) to authenticated;
revoke all on function public.cancel_dm_request(uuid) from public, anon;
grant execute on function public.cancel_dm_request(uuid) to authenticated;

create or replace function private.enforce_message_request_limits()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
declare
  v_uid uuid := auth.uid();
  v_recent_count integer;
begin
  if v_uid is null or v_uid <> new.requester_user_id then
    raise exception 'You can only send message requests from your own account.';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_uid::text, 0));

  if exists (
    select 1
      from public.message_requests mr
     where mr.requester_user_id = new.requester_user_id
       and mr.recipient_user_id = new.recipient_user_id
       and mr.status = 'declined'
       and mr.resolved_at > now() - interval '7 days'
  ) then
    raise exception 'You can send another request to this person 7 days after a declined request.';
  end if;

  select count(*) into v_recent_count
    from public.message_requests mr
   where mr.requester_user_id = v_uid
     and mr.created_at > now() - interval '1 hour';

  if v_recent_count >= 5 then
    raise exception 'Message request limit reached. Try again in an hour.';
  end if;

  select count(*) into v_recent_count
    from public.message_requests mr
   where mr.requester_user_id = v_uid
     and mr.created_at > now() - interval '24 hours';

  if v_recent_count >= 15 then
    raise exception 'Daily message request limit reached. Try again tomorrow.';
  end if;

  return new;
end;
$$;

drop trigger if exists message_requests_enforce_limits on public.message_requests;
create trigger message_requests_enforce_limits
before insert on public.message_requests
for each row execute function private.enforce_message_request_limits();

revoke all on function private.enforce_message_request_limits() from public, anon, authenticated;
