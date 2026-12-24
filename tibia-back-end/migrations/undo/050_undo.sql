-- Undo 050: open offline hunts end unpaid; training goes on as before.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 050 back at the same time. Then:
--   delete from api_schema_migrations where name = '050_offline_hunt.sql';
delete from home_idle_training where stage_key is not null;
alter table home_idle_training drop column if exists stage_key;
