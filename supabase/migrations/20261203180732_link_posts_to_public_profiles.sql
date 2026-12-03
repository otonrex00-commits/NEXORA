alter table public.posts add constraint posts_author_profile_fkey foreign key (author_user_id) references public.profiles(id) on delete cascade;
