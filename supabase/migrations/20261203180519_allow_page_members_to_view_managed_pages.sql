create or replace function private.is_page_member(target_page_id uuid)
returns boolean language sql stable security definer set search_path=public
as $$
 select exists(select 1 from public.page_members pm where pm.page_id=target_page_id and pm.user_id=auth.uid());
$$;
revoke all on function private.is_page_member(uuid) from public;
revoke all on function private.is_page_member(uuid) from anon;
grant execute on function private.is_page_member(uuid) to authenticated;

drop policy if exists pages_select_own on public.pages;
create policy pages_public_or_member_select on public.pages for select to authenticated
using (visibility='public' or owner_user_id=auth.uid() or private.is_page_member(id));

drop policy if exists page_members_select_self_or_owner on public.page_members;
create policy page_members_select_visible_to_members on public.page_members for select to authenticated
using (user_id=auth.uid() or private.is_page_member(page_id) or exists (
 select 1 from public.pages p where p.id=page_members.page_id and p.owner_user_id=auth.uid()
));
