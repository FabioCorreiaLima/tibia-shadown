-- Undoes 014_stage_danger.sql (drops home_stage_danger and the danger column). Run by hand only, never by migrate.
begin;
drop table if exists home_stage_danger;
alter table game_stage_open_run drop column if exists danger;
delete from api_schema_migrations where name = '014_stage_danger.sql';
commit;
