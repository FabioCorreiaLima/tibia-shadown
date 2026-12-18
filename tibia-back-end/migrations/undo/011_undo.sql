-- Undoes 011_mine_cave_ash_stages.sql (removes only its three stages, with their runs and progress). Run by hand only, never by migrate.
begin;
delete from game_stage_open_run where stage_id in ('mina_abandonada', 'caverna_de_cristal', 'campo_de_cinzas');
delete from game_stage_run where stage_id in ('mina_abandonada', 'caverna_de_cristal', 'campo_de_cinzas');
delete from game_stage_progress where stage_id in ('mina_abandonada', 'caverna_de_cristal', 'campo_de_cinzas');
delete from game_stage where id in ('mina_abandonada', 'caverna_de_cristal', 'campo_de_cinzas');
delete from api_schema_migrations where name = '011_mine_cave_ash_stages.sql';
commit;
