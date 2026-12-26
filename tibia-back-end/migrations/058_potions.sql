-- 058: only the healing and the stamina potions stay, sold by the alchemist.
-- The mana ones and the antidote did nothing in the game: they leave (switched off,
-- not deleted) and who has them gets healing potions of the same strength.
set local lock_timeout = '10s';

-- 1. The new potion, and what the healing ones do.
insert into home_item (
  game_key, game_order, name, item_type, friendly_type_name, description,
  level_to_use, level_to_do, price_to_sell, price_to_buy, efeito,
  equipment_weapon_onehand, rarity, stackable, max_stack, updated_at, status
)
select 'potion_stamina', 333, 'Poção de Stamina', 'consumable', 'Consumível', 'Tem gosto de sol da manhã e de café requentado.',
       1, 1, 125, 500, '+10 de stamina, uma por dia', true, 'uncommon', true, 20, now(), true
 where not exists (select 1 from home_item where game_key = 'potion_stamina');
update home_item set status = true where game_key = 'potion_stamina' and not status;
update home_item set efeito = 'Recupera 40% da vida contra o chefe da invasão', updated_at = now() where game_key = 'potion_health';
update home_item set efeito = 'Recupera 80% da vida contra o chefe da invasão', equipment_vocation = null, level_to_use = 1, level_to_do = 1, updated_at = now()
 where game_key = 'potion_strong_health';

-- 2. The ones that leave become healing potions, in the bags and on the market.
create temp table potion_swap (old_key text, new_key text) on commit drop;
insert into potion_swap values
  ('potion_mana', 'potion_health'), ('potion_antidote', 'potion_health'), ('potion_strong_mana', 'potion_strong_health');
update home_inventoryitem x set item_id = n.id
  from potion_swap s join home_item o on o.game_key = s.old_key join home_item n on n.game_key = s.new_key
 where x.item_id = o.id;
update home_marketitem x set item_id = n.id
  from potion_swap s join home_item o on o.game_key = s.old_key join home_item n on n.game_key = s.new_key
 where x.item_id = o.id;
update home_item set status = false, updated_at = now() where game_key in (select old_key from potion_swap);

-- 3. No monster leaves potions any more (chance 0; the rows stay).
update home_monsterloot x set drop_chance = 0
  from home_item i
 where i.id = x.item_id and i.game_key in ('potion_health', 'potion_strong_health');

-- 4. Only the alchemist sells them.
update home_npcitemssells x
   set itens = (x.itens - array['potion_health', 'potion_strong_health', 'potion_mana', 'potion_strong_mana', 'potion_antidote'])
  from home_npc n
 where n.id = x.npc_id and n.game_key in ('general', 'magic', 'alchemy');
update home_npcitemssells x
   set itens = '["potion_health", "potion_strong_health", "potion_stamina"]'::jsonb || (x.itens - 'potion_stamina')
  from home_npc n
 where n.id = x.npc_id and n.game_key = 'alchemy';

-- 5. The game downloads the new lists.
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
