-- Undo 058: the mana potions and the antidote come back, and monsters leave potions
-- again. What was changed into healing potions in the bags stays so: nothing says
-- which ones they were. The stamina potion is only switched off, because bags may have it.
-- Run by hand only, in one transaction (psql -1). Then:
--   delete from api_schema_migrations where name = '058_potions.sql';
update home_item set status = false, updated_at = now() where game_key = 'potion_stamina';
update home_item set status = true, updated_at = now() where game_key in ('potion_mana', 'potion_strong_mana', 'potion_antidote');
update home_item set efeito = 'Recupera 150 de vida', updated_at = now() where game_key = 'potion_health';
update home_item set efeito = 'Recupera 400 de vida', equipment_vocation = 'knight,paladin', level_to_use = 50, level_to_do = 50, updated_at = now() where game_key = 'potion_strong_health';
-- The chances 030, 043 and the later ones gave them.
update home_monsterloot x set drop_chance = case when i.game_key = 'potion_health' then 50 else 25 end
  from home_item i
 where i.id = x.item_id and i.game_key in ('potion_health', 'potion_strong_health');
update home_npcitemssells x set itens = x.itens || '["potion_health", "potion_mana", "potion_antidote"]'::jsonb
  from home_npc n where n.id = x.npc_id and n.game_key in ('general', 'magic');
update home_npcitemssells x
   set itens = '["potion_health", "potion_mana", "potion_strong_health", "potion_strong_mana", "potion_antidote"]'::jsonb
     || (x.itens - array['potion_health', 'potion_strong_health', 'potion_stamina'])
  from home_npc n where n.id = x.npc_id and n.game_key = 'alchemy';
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
