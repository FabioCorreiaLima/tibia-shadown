-- 038: the rarity belongs to each piece, not to the item. home_item keeps the
-- ordinary item; the piece says its rarity here and what it gained over the
-- ordinary one in bonus_equipment_attack and bonus_equipment_defense, columns
-- the site already has (src/modules/inventory/item-quality.ts). Empty means common.
alter table home_inventoryitem add column if not exists rarity varchar(16)
  check (rarity in ('uncommon', 'rare', 'epic', 'legendary'));
alter table home_equipmentitem add column if not exists rarity varchar(16)
  check (rarity in ('uncommon', 'rare', 'epic', 'legendary'));
alter table home_marketitem add column if not exists rarity varchar(16)
  check (rarity in ('uncommon', 'rare', 'epic', 'legendary'));

-- What was raised at the forge moves to the pieces the character has, with the
-- rarity and the 25% each it showed. home_forge_upgrade.rarities_gained stays
-- as it was, unread, so the undo can go back.
create temporary table raised_items on commit drop as
select f.player_id, i.id as item_id,
       (array['uncommon', 'rare', 'epic', 'legendary'])[least(4, f.rarities_gained
         + greatest(0, coalesce(array_position(array['common', 'uncommon', 'rare', 'epic', 'legendary'], i.rarity::text), 1) - 1))] as rarity,
       case when i.equipment_attack > 0 then greatest(1, round(i.equipment_attack * 0.25 * f.rarities_gained))::int else 0 end as attack,
       case when greatest(i.equipment_defense, i.equipment_armor) > 0
         then greatest(1, round(greatest(i.equipment_defense, i.equipment_armor) * 0.25 * f.rarities_gained))::int else 0 end as defense
  from home_forge_upgrade f join home_item i on i.game_key = f.item_key
 where f.rarities_gained > 0;

update home_inventoryitem x
   set rarity = r.rarity, bonus_equipment_attack = r.attack, bonus_equipment_defense = r.defense
  from raised_items r join home_inventory h on h.player_id = r.player_id
 where x.inventory_id = h.id and x.item_id = r.item_id;

update home_equipmentitem x
   set rarity = r.rarity, bonus_equipment_attack = r.attack, bonus_equipment_defense = r.defense
  from raised_items r join home_equipment e on e.player_id = r.player_id
 where x.equipment_id = e.id and x.item_id = r.item_id;
