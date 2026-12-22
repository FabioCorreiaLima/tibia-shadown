-- Undo 034: the dust of the characters is lost. Locks and the list of destroyed
-- items stay: they are the site's own tables.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 034 back at the same time. Then:
--   delete from api_schema_migrations where name = '034_dust.sql';
delete from home_gold_ledger where currency = 'dust';
alter table home_player drop column if exists dust;
