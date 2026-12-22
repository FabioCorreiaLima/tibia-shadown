-- Undo 041: every device has to sign in with the password again; no account changes.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 041 back at the same time. Then:
--   delete from api_schema_migrations where name = '041_remembered_logins.sql';
drop table if exists home_remembered_login;
