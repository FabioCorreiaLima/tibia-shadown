-- Undoes 009_vocations_spells_talents.sql. Run by hand only, never by migrate.
-- The four vocation rows are kept (migration 003 may have created them); only
-- what 009 added to them is removed.
begin;
drop table if exists home_talent_node;
delete from home_spells where game_key is not null;
drop index if exists home_spells_game_key_idx;
alter table home_spells drop column if exists game_key, drop column if exists game_order,
  drop column if exists cooldown, drop column if exists damage, drop column if exists heal_amount,
  drop column if exists cast_type, drop column if exists element, drop column if exists duration,
  drop column if exists area_radius, drop column if exists projectile_speed,
  drop column if exists damage_buff_multiplier, drop column if exists defense_buff,
  drop column if exists speed_buff_multiplier, drop column if exists taunt_targets,
  drop column if exists support_target_group, drop column if exists unlocked_by_default,
  drop column if exists orbit, drop column if exists icon_key;
drop index if exists home_vocation_game_key_idx;
alter table home_vocation drop column if exists game_key, drop column if exists max_health,
  drop column if exists max_mana, drop column if exists mana_regeneration,
  drop column if exists movement_speed, drop column if exists defense;
update home_content_version set version = version + 1, updated_at = now() where id = 1;
delete from api_schema_migrations where name = '009_vocations_spells_talents.sql';
commit;
