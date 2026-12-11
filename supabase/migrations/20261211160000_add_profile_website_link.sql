-- Add a first-class creator website link to the public Nexora profile.
alter table public.profiles
  add column if not exists website_url text;

alter table public.profiles
  drop constraint if exists profiles_website_url_length_check,
  add constraint profiles_website_url_length_check
    check (website_url is null or char_length(website_url) <= 2048);
