-- Apply active account restrictions to edits as well as new content.
drop trigger if exists enforce_post_restrictions on public.posts;
create trigger enforce_post_restrictions before insert or update on public.posts for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_comment_restrictions on public.post_comments;
create trigger enforce_comment_restrictions before insert or update on public.post_comments for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_message_restrictions on public.messages;
create trigger enforce_message_restrictions before insert or update on public.messages for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_story_restrictions on public.stories;
create trigger enforce_story_restrictions before insert or update on public.stories for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_circle_post_restrictions on public.circle_posts;
create trigger enforce_circle_post_restrictions before insert or update on public.circle_posts for each row execute function private.enforce_user_restrictions();
drop trigger if exists enforce_media_asset_restrictions on public.media_assets;
create trigger enforce_media_asset_restrictions before insert or update on public.media_assets for each row execute function private.enforce_user_restrictions();
