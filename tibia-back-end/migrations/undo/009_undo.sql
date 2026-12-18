-- Undoes 009_vocations_spells_talents.sql. Run by hand only, never by migrate.
-- The four vocation rows are kept (migration 003 may have created them); only
-- what 009 added to them is removed.
begin;
drop table if exists home_talent_node;
drop table if exists home_talent_tree;
delete from home_spells where game_key is not null;
drop index if exists home_spells_game_key_idx;
alter table home_spells drop column if exists game_key, drop column if exists cooldown,
  drop column if exists damage, drop column if exists effect_data;
alter table home_vocation drop column if exists start_health, drop column if exists start_mana,
  drop column if exists mana_regeneration, drop column if exists movement_speed,
  drop column if exists defense, drop column if exists selection_text;
update home_content_version set version = version + 1, updated_at = now() where id = 1;
delete from api_schema_migrations where name = '009_vocations_spells_talents.sql';
commit;
