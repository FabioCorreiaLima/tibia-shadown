-- 043: nine new monsters drawn for the game, where they live and what each drops.
-- Only new rows in home_monster, home_locationmonster and home_monsterloot;
-- nothing that was there changes. The lists follow 030 and 031: what a family
-- carries, and the level of the stage.
set local lock_timeout = '10s';

-- 1. The monsters.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
select v.game_key, v.name, v.health, v.attack, null, v.experience, v.game_key, v.description, true
  from (values
  ('shadowwolf', 'Lobo Sombrio', 160, 12, 40, 'Caça em silêncio entre as árvores e só mostra os olhos amarelos quando já é tarde.'),
  ('skeletonwarrior', 'Esqueleto Guerreiro', 1100, 34, 410, 'Morreu de armadura e continua de guarda. Ninguém avisou que a guerra acabou.'),
  ('reapermage', 'Mago Ceifador', 1300, 46, 480, 'A luz do cajado é feita das almas que ele recolheu, e ainda cabe mais uma.'),
  ('hornedskeleton', 'Esqueleto Bárbaro', 1200, 36, 450, 'O escudo já era velho quando ele morreu. O gosto por briga continua novo.'),
  ('skeletonarcher', 'Esqueleto Arqueiro', 900, 38, 350, 'Sem olhos e sem pressa, ele ainda acerta de longe.'),
  ('lich', 'Lich Coroado', 2000, 42, 740, 'Foi rei, foi mago e não aceitou deixar de ser nenhum dos dois.'),
  ('shadowmantis', 'Louva-a-Deus Sombrio', 1450, 36, 540, 'Fica imóvel na névoa até alguém passar perto demais das garras.'),
  ('bonedragon', 'Dragão de Ossos', 4200, 62, 1560, 'O lich juntou os ossos um por um. O fogo voltou sozinho.'),
  ('shadowdragon', 'Dragão Sombrio', 4800, 66, 1780, 'Dorme em cima dos tronos vazios e acorda com fome.')
  ) as v(game_key, name, health, attack, experience, description)
on conflict (game_key) where game_key is not null do nothing;

-- 2. Where they live.
insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from (values
  ('dark_forest', 'shadowwolf'),
  ('bosque_das_ruinas', 'shadowwolf'),
  ('lich_inferno', 'skeletonwarrior'),
  ('lich_inferno', 'hornedskeleton'),
  ('lich_inferno', 'skeletonarcher'),
  ('lich_inferno', 'lich'),
  ('lich_inferno', 'reapermage'),
  ('lich_inferno', 'bonedragon'),
  ('lich_inferno', 'shadowdragon'),
  ('terra_dos_mortos', 'skeletonwarrior'),
  ('terra_dos_mortos', 'hornedskeleton'),
  ('terra_dos_mortos', 'skeletonarcher'),
  ('terra_dos_mortos', 'reapermage'),
  ('terra_dos_mortos', 'bonedragon'),
  ('terra_dos_mortos', 'shadowdragon'),
  ('terra_amaldicoada', 'lich'),
  ('terra_amaldicoada', 'shadowmantis')
  ) as v(stage, monster)
  join home_location l on l.game_key = v.stage
  join home_monster m on m.game_key = v.monster
 where not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 3. What they drop.
create temp table carries (race text, item_type text, vocation text) on commit drop;
insert into carries values
  ('shadowwolf', 'boots', null), ('shadowwolf', 'legs', null), ('shadowwolf', 'amulet', null), ('shadowwolf', 'ring', null), ('shadowwolf', 'distance', null),
  ('skeletonwarrior', 'sword', null), ('skeletonwarrior', 'axe', null), ('skeletonwarrior', 'shield', null), ('skeletonwarrior', 'body', 'knight'), ('skeletonwarrior', 'head', 'knight'), ('skeletonwarrior', 'legs', 'knight'), ('skeletonwarrior', 'boots', 'knight'),
  ('reapermage', 'wand', null), ('reapermage', 'rod', null), ('reapermage', 'spellbook', null), ('reapermage', 'ring', null), ('reapermage', 'body', 'sorcerer'), ('reapermage', 'head', 'sorcerer'), ('reapermage', 'legs', 'druid'), ('reapermage', 'boots', 'druid'),
  ('hornedskeleton', 'axe', null), ('hornedskeleton', 'club', null), ('hornedskeleton', 'shield', null), ('hornedskeleton', 'head', 'knight'), ('hornedskeleton', 'body', 'knight'), ('hornedskeleton', 'boots', 'knight'),
  ('skeletonarcher', 'distance', null), ('skeletonarcher', 'ammo', null), ('skeletonarcher', 'head', 'paladin'), ('skeletonarcher', 'body', 'paladin'), ('skeletonarcher', 'legs', 'paladin'), ('skeletonarcher', 'boots', 'paladin'),
  ('lich', 'wand', null), ('lich', 'rod', null), ('lich', 'spellbook', null), ('lich', 'amulet', null), ('lich', 'trinket', null), ('lich', 'head', 'sorcerer'), ('lich', 'body', 'druid'), ('lich', 'legs', 'sorcerer'),
  ('shadowmantis', 'sword', null), ('shadowmantis', 'boots', null), ('shadowmantis', 'legs', null), ('shadowmantis', 'amulet', null), ('shadowmantis', 'ring', null),
  ('bonedragon', 'club', null), ('bonedragon', 'distance', null), ('bonedragon', 'ammo', null), ('bonedragon', 'amulet', null), ('bonedragon', 'body', 'paladin'), ('bonedragon', 'legs', 'paladin'),
  ('shadowdragon', 'sword', null), ('shadowdragon', 'wand', null), ('shadowdragon', 'ring', null), ('shadowdragon', 'trinket', null), ('shadowdragon', 'head', null), ('shadowdragon', 'shield', null);

create temp table carries_item (race text, game_key text) on commit drop;
insert into carries_item values
  ('shadowwolf', 'potion_health'),
  ('skeletonwarrior', 'potion_health'), ('skeletonwarrior', 'torch'),
  ('reapermage', 'potion_mana'), ('reapermage', 'potion_strong_mana'), ('reapermage', 'scroll_xp'),
  ('hornedskeleton', 'potion_health'), ('hornedskeleton', 'torch'),
  ('skeletonarcher', 'potion_health'),
  ('lich', 'potion_strong_mana'), ('lich', 'scroll_xp'),
  ('shadowmantis', 'potion_strong_health'),
  ('bonedragon', 'potion_strong_health'), ('bonedragon', 'scroll_xp'),
  ('shadowdragon', 'potion_strong_health'), ('shadowdragon', 'potion_strong_mana'), ('shadowdragon', 'scroll_xp');

insert into home_monsterloot (
  monster_id, item_id, drop_chance, drop_min, drop_max,
  max_bonus_attack, max_bonus_defense, max_bonus_food_heal_amount, max_bonus_food_mana_amount, max_bonus_magic,
  max_bonus_potion_attack_amount, max_bonus_potion_defense_amount, max_bonus_potion_effect_duration,
  max_bonus_potion_heal_amount, max_bonus_potion_mana_amount, max_bonus_movement_speed_to_travel, max_bonus_slot,
  bonus_attack_chance, bonus_defense_chance, bonus_food_heal_amount_chance, bonus_food_mana_amount_chance,
  bonus_magic_chance, bonus_potion_attack_amount_chance, bonus_potion_defense_amount_chance,
  bonus_potion_effect_duration_chance, bonus_potion_heal_amount_chance, bonus_potion_mana_amount_chance,
  bonus_movement_speed_to_travel_chance, bonus_slot_chance, bonus_potion_magic_amount_chance,
  bonus_potion_movement_speed_to_travel_amount_chance, max_bonus_potion_magic_amount,
  max_bonus_potion_movement_speed_to_travel_amount)
select m.id, i.id,
       case i.rarity when 'common' then 50 when 'uncommon' then 25 when 'rare' then 10 when 'epic' then 3 when 'legendary' then 0.6 else 1 end,
       1, 1,
       0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  from home_monster m
  join home_item i on i.game_key is not null and i.status and i.item_type not in ('material', 'backpack')
 where (exists (select 1 from carries_item k where k.race = m.game_key and k.game_key = i.game_key)
     or exists (select 1 from carries c where c.race = m.game_key and c.item_type = i.item_type
          and (c.vocation is null or coalesce(i.equipment_vocation, '') = '' or i.equipment_vocation like '%' || c.vocation || '%')))
   and exists (
     select 1 from home_locationmonster lm join home_location l on l.id = lm.location_id
      where lm.monster_id = m.id and l.game_key is not null
        and greatest(i.level_to_use, 1) between greatest(l.level_requirement, 1) - 15 and greatest(l.level_requirement, 1) + 3)
on conflict (item_id, monster_id) do nothing;

-- 4. Each must have something to drop in every stage it lives in.
do $$
declare
  missing text;
begin
  select string_agg(l.game_key || '/' || m.game_key, ', ') into missing
    from home_location l
    join home_locationmonster lm on lm.location_id = l.id
    join home_monster m on m.id = lm.monster_id and m.game_key in (select race from carries)
   where l.game_key is not null and not exists (
     select 1 from home_monsterloot x join home_item i on i.id = x.item_id
      where x.monster_id = m.id
        and greatest(i.level_to_use, 1) between greatest(l.level_requirement, 1) - 15 and greatest(l.level_requirement, 1) + 3);
  if missing is not null then
    raise exception '043: nothing to drop for %', missing;
  end if;
end $$;
