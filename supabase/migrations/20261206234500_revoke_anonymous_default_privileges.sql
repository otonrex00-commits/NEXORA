-- Restrict future objects created by the migration role.
-- Supabase-managed supabase_admin defaults are not mutable from this project role.
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke all on sequences from anon;
alter default privileges in schema public revoke all on functions from anon;
