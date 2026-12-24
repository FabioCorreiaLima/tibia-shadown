-- Undo 051: pieces protect from nothing again. A trinket being worn goes back
-- to the bag, in the first place after the last one used.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 051 back at the same time. Then:
--   delete from api_schema_migrations where name = '051_elements.sql';
insert into home_inventoryitem (inventory_id, inventory_slot, item_id, quantity,
  rarity, bonus_equipment_attack, bonus_equipment_defense,
  bonus_equipment_magic, bonus_equipment_slots, bonus_food_heal_amount,
  bonus_food_mana_amount, bonus_potion_attack_amount, bonus_potion_defense_amount,
  bonus_potion_effect_duration, bonus_potion_heal_amount, bonus_potion_mana_amount,
  bonus_equipment_movement_speed_to_travel, bonus_potion_magic_amount, bonus_potion_movement_speed_to_travel_amount)
select i.id, coalesce((select max(b.inventory_slot) + 1 from home_inventoryitem b where b.inventory_id = i.id), 0), x.item_id, x.quantity,
  x.rarity, x.bonus_equipment_attack, x.bonus_equipment_defense,
  x.bonus_equipment_magic, x.bonus_equipment_slots, x.bonus_food_heal_amount,
  x.bonus_food_mana_amount, x.bonus_potion_attack_amount, x.bonus_potion_defense_amount,
  x.bonus_potion_effect_duration, x.bonus_potion_heal_amount, x.bonus_potion_mana_amount,
  x.bonus_equipment_movement_speed_to_travel, x.bonus_potion_magic_amount, x.bonus_potion_movement_speed_to_travel_amount
  from home_equipmentitem x
  join home_equipment e on e.id = x.equipment_id
  join home_inventory i on i.player_id = e.player_id
 where x.slot = 'trinket';
alter table home_equipment drop column if exists trinket_id;
delete from home_favoriteequipmentitem where equipment_slot_id in (select id from home_equipmentitem where slot = 'trinket');
delete from home_equipmentitem where slot = 'trinket';
update home_item set equipment_slot = null where item_type = 'trinket' and equipment_slot = 'trinket';
alter table home_item drop column if exists protecao_elementos;
update home_content_version set version = version + 1, updated_at = now() where id = 1;
