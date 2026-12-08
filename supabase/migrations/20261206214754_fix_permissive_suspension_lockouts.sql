-- These lockout policies must be restrictive: permissive policies are OR-combined.
drop policy if exists video_comments_suspension_lockout on public.video_comments;
create policy video_comments_suspension_lockout
on public.video_comments
as restrictive
for all
to authenticated
using (not private.current_user_is_suspended())
with check (not private.current_user_is_suspended());

drop policy if exists video_reactions_suspension_lockout on public.video_reactions;
create policy video_reactions_suspension_lockout
on public.video_reactions
as restrictive
for all
to authenticated
using (not private.current_user_is_suspended())
with check (not private.current_user_is_suspended());
