-- Undo 054: closed networks open again; the bans of accounts stay.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 054 back at the same time. Then:
--   delete from api_schema_migrations where name = '054_ban_by_address.sql';
alter table home_customuser drop column if exists ban_address_until;
alter table home_customuser drop column if exists ban_address;
alter table home_customuser drop column if exists last_address;
