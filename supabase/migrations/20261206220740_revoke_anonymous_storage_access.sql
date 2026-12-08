-- Storage is private and has no anonymous policies; remove direct anon grants.
revoke all privileges on all tables in schema storage from anon;
revoke all privileges on all sequences in schema storage from anon;
