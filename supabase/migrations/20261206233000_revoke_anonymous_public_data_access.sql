-- NEXORA has no anonymous RLS policies on public tables.
-- Remove direct anonymous table/sequence privileges as defense in depth;
-- authenticated and service_role grants remain unchanged.
revoke all privileges on all tables in schema public from anon;
revoke all privileges on all sequences in schema public from anon;
