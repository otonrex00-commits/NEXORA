-- Merge equivalent read permissions and remove policies already covered by broader rules.
drop policy if exists reports_moderation_read on public.content_reports;
drop policy if exists reports_read_own on public.content_reports;
create policy reports_moderation_or_owner_read on public.content_reports
for select to authenticated
using (private.has_platform_role(ARRAY['owner'::text,'admin'::text,'moderator'::text]) or reporter_user_id = (select auth.uid()));

drop policy if exists creator_verification_admin_read on public.creator_verification_requests;
drop policy if exists creator_verification_read on public.creator_verification_requests;
create policy creator_verification_admin_or_owner_read on public.creator_verification_requests
for select to authenticated
using (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin' or user_id = (select auth.uid()));

drop policy if exists restriction_appeals_moderation_read on public.restriction_appeals;
drop policy if exists restriction_appeals_read_self on public.restriction_appeals;
create policy restriction_appeals_moderation_or_owner_read on public.restriction_appeals
for select to authenticated
using (private.has_platform_role(ARRAY['owner'::text,'admin'::text,'moderator'::text]) or user_id = (select auth.uid()));

drop policy if exists posts_select_own on public.posts;
drop policy if exists user_restrictions_read_self on public.user_restrictions;
