-- Undoes 012_daily_tasks.sql (drops its two tables; gems already paid stay in game_gem_ledger). Run by hand only, never by migrate.
begin;
drop table if exists home_daily_task_progress;
drop table if exists home_daily_task;
delete from api_schema_migrations where name = '012_daily_tasks.sql';
commit;
