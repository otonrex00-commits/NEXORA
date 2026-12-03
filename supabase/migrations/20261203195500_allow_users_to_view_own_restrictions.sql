create policy user_restrictions_read_self on public.user_restrictions
  for select to authenticated using (user_id = (select auth.uid()));