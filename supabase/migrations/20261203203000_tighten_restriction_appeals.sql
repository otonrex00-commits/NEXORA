-- Tighten appeal ownership and prevent staff from rewriting the appeal subject.
drop policy if exists restriction_appeals_submit_self on public.restriction_appeals;
create policy restriction_appeals_submit_self on public.restriction_appeals
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.user_restrictions r
      where r.id = restriction_id and r.user_id = (select auth.uid())
    )
  );
revoke update on public.restriction_appeals from authenticated;
grant update (status, admin_response, reviewed_by, reviewed_at)
  on public.restriction_appeals to authenticated;
