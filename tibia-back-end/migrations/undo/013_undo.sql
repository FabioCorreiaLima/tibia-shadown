-- Undoes 013_daily_creature.sql (drops its table). Run by hand only, never by migrate.
begin;
drop table if exists home_daily_creature;
delete from api_schema_migrations where name = '013_daily_creature.sql';
commit;
