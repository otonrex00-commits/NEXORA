drop policy if exists call_participants_self_insert on public.call_participants;
create policy call_participants_creator_insert on public.call_participants
for insert to authenticated
with check (exists (
  select 1 from public.call_sessions cs
  where cs.id = call_id and cs.created_by = auth.uid()
));
