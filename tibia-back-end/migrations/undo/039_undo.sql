-- Undo 039: the three keys leave the bags and the market. Their rows stay in
-- home_item, switched off, because the market's history may point to them.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 039 back at the same time. Then:
--   delete from api_schema_migrations where name = '039_keys_of_six_chests.sql';
create temp table chest_keys on commit drop as
  select id from home_item where game_key in ('chave_de_madeira', 'chave_de_ferro', 'chave_de_platina');
delete from home_favoriteinventoryitem where inventory_slot_id in (
  select id from home_inventoryitem where item_id in (select id from chest_keys));
delete from home_inventoryitem where item_id in (select id from chest_keys);
delete from home_marketitem where item_id in (select id from chest_keys);
update home_item set status = false where id in (select id from chest_keys);
update home_content_version set version = version + 1, updated_at = now() where id = 1;
