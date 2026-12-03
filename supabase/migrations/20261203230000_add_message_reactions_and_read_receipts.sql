create table if not exists public.message_reactions (
 message_id uuid not null references public.messages(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 reaction text not null check (reaction in ('like','love','laugh','wow','sad','celebrate')),
 created_at timestamptz not null default now(), primary key(message_id,user_id,reaction));
alter table public.message_reactions enable row level security;
create policy "message_reactions_member_select" on public.message_reactions for select to authenticated using (exists(select 1 from public.messages m join public.conversation_members cm on cm.conversation_id=m.conversation_id where m.id=message_reactions.message_id and cm.user_id=(select auth.uid())));
create policy "message_reactions_member_insert" on public.message_reactions for insert to authenticated with check (user_id=(select auth.uid()) and exists(select 1 from public.messages m join public.conversation_members cm on cm.conversation_id=m.conversation_id where m.id=message_reactions.message_id and cm.user_id=(select auth.uid())));
create policy "message_reactions_owner_delete" on public.message_reactions for delete to authenticated using(user_id=(select auth.uid()));
create policy "message_reactions_owner_update" on public.message_reactions for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()) and exists(select 1 from public.messages m join public.conversation_members cm on cm.conversation_id=m.conversation_id where m.id=message_reactions.message_id and cm.user_id=(select auth.uid())));
create policy "message_reactions_suspension_lockout" on public.message_reactions for all to authenticated using(not private.current_user_is_suspended()) with check(not private.current_user_is_suspended());
create table if not exists public.message_receipts (
 message_id uuid not null references public.messages(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 delivered_at timestamptz not null default now(), read_at timestamptz,
 primary key(message_id,user_id));
alter table public.message_receipts enable row level security;
create policy "message_receipts_member_select" on public.message_receipts for select to authenticated using(exists(select 1 from public.messages m join public.conversation_members cm on cm.conversation_id=m.conversation_id where m.id=message_receipts.message_id and cm.user_id=(select auth.uid())));
create policy "message_receipts_owner_insert" on public.message_receipts for insert to authenticated with check(user_id=(select auth.uid()) and exists(select 1 from public.messages m join public.conversation_members cm on cm.conversation_id=m.conversation_id where m.id=message_receipts.message_id and cm.user_id=(select auth.uid()) and m.sender_user_id<>user_id));
create policy "message_receipts_owner_update" on public.message_receipts for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()) and exists(select 1 from public.messages m join public.conversation_members cm on cm.conversation_id=m.conversation_id where m.id=message_receipts.message_id and cm.user_id=(select auth.uid()) and m.sender_user_id<>user_id));
create policy "message_receipts_suspension_lockout" on public.message_receipts for all to authenticated using(not private.current_user_is_suspended()) with check(not private.current_user_is_suspended());
create index if not exists message_reactions_message_idx on public.message_reactions(message_id);
create index if not exists message_receipts_user_read_idx on public.message_receipts(user_id,read_at);
