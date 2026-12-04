create or replace function private.guard_video_ready_status()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.status = 'ready'
     and (tg_op = 'INSERT' or old.status is distinct from 'ready')
     and coalesce(auth.jwt()->'app_metadata'->>'role','') <> 'admin'
     and coalesce(auth.jwt()->>'role','') <> 'service_role' then
    raise exception 'Only an authorized NEXORA admin or trusted media processor can approve video publication';
  end if;
  return new;
end;
$$;
