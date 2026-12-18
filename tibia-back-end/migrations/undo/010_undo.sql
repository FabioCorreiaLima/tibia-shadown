-- Undoes 010_talents_from_upgrades.sql. Run by hand only, never by migrate.
begin;
delete from home_talent_node where game_key in ('hunter_instinct', 'regeneration');
update home_content_version set version = version + 1, updated_at = now() where id = 1;
delete from api_schema_migrations where name = '010_talents_from_upgrades.sql';
commit;
