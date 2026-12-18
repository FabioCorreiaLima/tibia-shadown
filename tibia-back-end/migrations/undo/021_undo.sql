-- Undo 021: empties the server bag and gear again. Before 021 these tables held no rows,
-- so this removes only what 021 copied plus whatever the game changed since.
update home_equipment set weapon_id = null, armor_id = null, leg_id = null, boots_id = null, helmet_id = null,
  shield_id = null, ring_id = null, amulet_id = null, backpack_id = null, ammo_id = null;
delete from home_equipmentitem;
delete from home_inventoryitem;
delete from api_schema_migrations where name = '021_player_items_from_saves.sql';
