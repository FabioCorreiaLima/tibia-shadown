-- Undoes 008_items_in_home_tables.sql. Run by hand only, never by migrate.
begin;
delete from home_npcitemssells where npc_id in (select id from home_npc where game_key is not null);
delete from home_npc where game_key is not null;
delete from home_item where game_key is not null;
drop index if exists home_npc_game_key_idx;
alter table home_npc drop column if exists game_key;
drop index if exists home_item_game_key_idx;
alter table home_item drop column if exists game_key, drop column if exists game_order,
  drop column if exists rarity, drop column if exists equipment_slot,
  drop column if exists equipment_armor, drop column if exists max_stack,
  drop column if exists max_durability;
drop table if exists home_content_version;
delete from api_schema_migrations where name = '008_items_in_home_tables.sql';
commit;
