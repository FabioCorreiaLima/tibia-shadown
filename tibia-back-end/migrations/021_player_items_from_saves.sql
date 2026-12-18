-- 021: the bag and the gear move to the server.
-- Copies, once, each character's bag and worn items from the game save
-- (game_player_state.state.player.inventory) into the tables the site already has:
-- home_inventoryitem (bag, in the save's order) and home_equipmentitem plus the
-- matching home_equipment column (worn items). A character with no bag in its save
-- gets the starter kit, the same one a new character gets.
-- Only characters whose home_inventory and home_equipment hold no items are touched,
-- so no existing row changes and running it twice does nothing more.
-- Undo: migrations/undo/021_undo.sql.

-- Every character has its holders (made for new characters since 001; this covers any gap).
insert into home_inventory (slots, player_id)
select 20, p.id from home_player p
on conflict (player_id) do nothing;

insert into home_equipment (player_id)
select p.id from home_player p
on conflict (player_id) do nothing;

create temp table _021_todo on commit drop as
select p.id as player_id, hi.id as inventory_id, he.id as equipment_id,
       case when jsonb_typeof(s.state->'player'->'inventory'->'bag') = 'array'
            then s.state->'player'->'inventory' end as inv
  from home_player p
  join home_inventory hi on hi.player_id = p.id
  join home_equipment he on he.player_id = p.id
  left join game_player_state s on s.player_id = p.id
 where not exists (select 1 from home_inventoryitem x where x.inventory_id = hi.id)
   and not exists (select 1 from home_equipmentitem x where x.equipment_id = he.id);

-- The starter kit, in the order the game lays it out (keep in step with bag.ts starterKit()).
create temp table _021_kit on commit drop as
select * from (values
  ('bag', 'potion_health', 5, 0), ('bag', 'potion_mana', 3, 1), ('bag', 'potion_antidote', 1, 2),
  ('bag', 'rope', 1, 3), ('bag', 'torch', 6, 4), ('bag', 'shield_wood', 1, 5),
  ('bag', 'helmet_leather', 1, 6), ('bag', 'wand_spark', 1, 7), ('bag', 'bow', 1, 8),
  ('bag', 'arrow', 50, 9), ('bag', 'ring_life', 1, 10), ('bag', 'scroll_xp', 1, 11),
  ('weapon', 'sword_short', 1, 0), ('body', 'armor_leather', 1, 0), ('legs', 'legs_leather', 1, 0),
  ('boots', 'boots_leather', 1, 0), ('backpack', 'backpack', 1, 0)
) as k(place, game_key, qty, pos);

create temp table _021_items on commit drop as
-- Bags from the saves, keeping their order.
select t.player_id, t.inventory_id, t.equipment_id, 'bag'::text as place,
       e.value->>'id' as game_key, greatest(coalesce((e.value->>'qty')::int, 1), 1) as qty, (e.ordinality - 1)::int as pos
  from _021_todo t, jsonb_array_elements(t.inv->'bag') with ordinality e
 where t.inv is not null and e.value->>'id' is not null
union all
-- Worn items from the saves; arrows carry their count.
select t.player_id, t.inventory_id, t.equipment_id, w.key, w.value,
       case when w.key = 'ammo' then greatest(coalesce((t.inv->>'ammo_count')::int, 1), 1) else 1 end, 0
  from _021_todo t, jsonb_each_text(coalesce(t.inv->'equipment', '{}'::jsonb)) w
 where t.inv is not null and w.value <> ''
   and w.key in ('weapon', 'body', 'legs', 'boots', 'head', 'shield', 'ring', 'amulet', 'backpack', 'ammo')
union all
-- The starter kit for characters with no bag in their save.
select t.player_id, t.inventory_id, t.equipment_id, k.place, k.game_key, k.qty, k.pos
  from _021_todo t, _021_kit k
 where t.inv is null;

insert into home_inventoryitem (
  quantity, inventory_slot, item_id, inventory_id,
  bonus_equipment_attack, bonus_equipment_defense, bonus_equipment_magic, bonus_equipment_slots,
  bonus_food_heal_amount, bonus_food_mana_amount, bonus_potion_attack_amount, bonus_potion_defense_amount,
  bonus_potion_effect_duration, bonus_potion_heal_amount, bonus_potion_mana_amount,
  bonus_equipment_movement_speed_to_travel, bonus_potion_magic_amount, bonus_potion_movement_speed_to_travel_amount
)
select x.qty, x.pos, i.id, x.inventory_id, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  from _021_items x
  join (select distinct on (game_key) id, game_key from home_item where game_key is not null order by game_key, id) i
    on i.game_key = x.game_key
 where x.place = 'bag';

insert into home_equipmentitem (
  equipment_id, slot, item_id, quantity,
  bonus_equipment_attack, bonus_equipment_defense, bonus_equipment_magic, bonus_equipment_slots,
  bonus_food_heal_amount, bonus_food_mana_amount, bonus_potion_attack_amount, bonus_potion_defense_amount,
  bonus_potion_effect_duration, bonus_potion_heal_amount, bonus_potion_mana_amount,
  bonus_equipment_movement_speed_to_travel, bonus_potion_magic_amount, bonus_potion_movement_speed_to_travel_amount
)
select x.equipment_id, x.place, i.id, x.qty, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  from _021_items x
  join (select distinct on (game_key) id, game_key from home_item where game_key is not null order by game_key, id) i
    on i.game_key = x.game_key
 where x.place <> 'bag';

-- Point each home_equipment column at the item worn in that slot.
update home_equipment he set
  weapon_id   = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'weapon'   order by id limit 1), he.weapon_id),
  armor_id    = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'body'     order by id limit 1), he.armor_id),
  leg_id      = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'legs'     order by id limit 1), he.leg_id),
  boots_id    = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'boots'    order by id limit 1), he.boots_id),
  helmet_id   = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'head'     order by id limit 1), he.helmet_id),
  shield_id   = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'shield'   order by id limit 1), he.shield_id),
  ring_id     = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'ring'     order by id limit 1), he.ring_id),
  amulet_id   = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'amulet'   order by id limit 1), he.amulet_id),
  backpack_id = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'backpack' order by id limit 1), he.backpack_id),
  ammo_id     = coalesce((select id from home_equipmentitem w where w.equipment_id = he.id and w.slot = 'ammo'     order by id limit 1), he.ammo_id)
 where he.id in (select equipment_id from _021_todo);
