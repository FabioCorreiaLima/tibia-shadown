-- Undo 038: every piece goes back to the ordinary item. Rarities raised at the
-- forge before 038 come back, because rarities_gained was kept; the ones that
-- fell or were raised after it are lost.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 038 back at the same time. Then:
--   delete from api_schema_migrations where name = '038_rarity_of_each_piece.sql';
update home_inventoryitem set bonus_equipment_attack = 0, bonus_equipment_defense = 0 where rarity is not null;
update home_equipmentitem set bonus_equipment_attack = 0, bonus_equipment_defense = 0 where rarity is not null;
update home_marketitem set bonus_equipment_attack = 0, bonus_equipment_defense = 0 where rarity is not null;
alter table home_inventoryitem drop column if exists rarity;
alter table home_equipmentitem drop column if exists rarity;
alter table home_marketitem drop column if exists rarity;
