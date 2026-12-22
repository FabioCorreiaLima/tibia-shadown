-- 031: four new stages, their bosses and six new monsters, with what each drops.
-- Only new rows in home_location, home_monster, home_locationmonster and
-- home_monsterloot; nothing that was there changes. The lists follow 030: what a
-- family carries, and the level of the stage.
set local lock_timeout = '10s';

-- 1. The stages, after the ones of the city.
insert into home_location (game_key, name, description, level_requirement, pos, city_id, image, pvp, temple, status)
select v.game_key, v.name, v.description, v.level,
       (select coalesce(max(pos), 0) from home_location where game_key is not null) + v.place,
       (select min(id) from home_city where name = 'Shadown'), null, false, false, true
  from (values
  ('bosque_das_ruinas', 'Bosque das Ruínas', 'Árvores mágicas crescem sobre torres e colunas caídas, e um culto se esconde entre elas. Chefe: Arquimago Rubro.', 18, 1),
  ('templo_em_ruinas', 'Templo em Ruínas', 'Salões de pedra com altar, estátuas e tesouros, tomados por um culto. Chefe: Profeta do Templo.', 60, 2),
  ('terra_dos_mortos', 'Terra dos Mortos', 'Um vale de ossos, tronos e lagos verdes, onde o rei gigante ainda tenta sair do chão. Chefe: Lorde Vampiro.', 100, 3),
  ('terra_amaldicoada', 'Terra Amaldiçoada', 'A terra virou carne: raízes vermelhas, plantas com dentes e olhos por toda parte. Chefe: Feiticeiro da Carne.', 120, 4)
  ) as v(game_key, name, description, level, place)
on conflict (game_key) where game_key is not null do nothing;

-- 2. The monsters and bosses.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
select v.game_key, v.name, v.health, v.attack, v.defense, v.experience, v.race, v.description, true
  from (values
('cultist', 'Cultista', 640, 22, null, 240, 'cultist', null),
  ('cursedcultist', 'Cultista Amaldiçoado', 1555, 43, null, 580, 'cursedcultist', null),
  ('darkmage', 'Mago das Trevas', 1400, 44, null, 520, 'darkmage', null),
  ('skeletonmage', 'Esqueleto Mago', 980, 32, null, 365, 'skeletonmage', null),
  ('vampire', 'Vampiro', 1250, 38, null, 470, 'vampire', null),
  ('vampirenoble', 'Vampiro Nobre', 1700, 48, null, 640, 'vampirenoble', null),
  ('crimson_archmage', 'Arquimago Rubro', 3400, null, 7, 2300, 'boss', 'Achou um livro proibido debaixo das ruínas e nunca mais saiu do bosque. O fogo vermelho do cajado não se apaga, e quem chega perto vira lenha para ele.'),
  ('temple_prophet', 'Profeta do Templo', 7600, null, 10, 7600, 'boss', 'Ouviu a gárgula de pedra falar e juntou um culto em volta dela. Enquanto o fogo do altar arde, ele acredita que não pode morrer.'),
  ('vampire_lord', 'Lorde Vampiro', 11600, null, 13, 14800, 'boss', 'Quando o rei gigante caiu, ele tomou o trono de ossos. Bebe o sangue de quem invade o vale e fecha as próprias feridas com ele.'),
  ('flesh_warlock', 'Feiticeiro da Carne', 13800, null, 14, 19000, 'boss', 'Plantou carne no lugar de sementes e a terra respondeu. O espectro preso no cajado dele come tudo o que o olho gigante enxerga.')
  ) as v(game_key, name, health, attack, defense, experience, race, description)
on conflict (game_key) where game_key is not null do nothing;

-- 3. Where they live. In Inferno de Lich they only pass by: quantity 0.
insert into home_locationmonster (quantity, location_id, monster_id)
select v.quantity, l.id, m.id
  from (values
  ('bosque_das_ruinas', 'cultist', 1), ('bosque_das_ruinas', 'skeleton', 1), ('bosque_das_ruinas', 'bushsniper', 1), ('bosque_das_ruinas', 'bushmage', 1), ('bosque_das_ruinas', 'skeletonsoldier', 1), ('bosque_das_ruinas', 'darkmage', 1), ('bosque_das_ruinas', 'crimson_archmage', 1),
  ('templo_em_ruinas', 'cultist', 1), ('templo_em_ruinas', 'cursedcultist', 1), ('templo_em_ruinas', 'skeletonmage', 1), ('templo_em_ruinas', 'darkmage', 1), ('templo_em_ruinas', 'darksprite', 1), ('templo_em_ruinas', 'darkfiresprite', 1), ('templo_em_ruinas', 'temple_prophet', 1),
  ('terra_dos_mortos', 'vampire', 1), ('terra_dos_mortos', 'vampirenoble', 1), ('terra_dos_mortos', 'skeletonmage', 1), ('terra_dos_mortos', 'skeletonelite', 1), ('terra_dos_mortos', 'darksprite', 1), ('terra_dos_mortos', 'vampire_lord', 1),
  ('terra_amaldicoada', 'cursedcultist', 1), ('terra_amaldicoada', 'darkmage', 1), ('terra_amaldicoada', 'vampirenoble', 1), ('terra_amaldicoada', 'darkslimelarge', 1), ('terra_amaldicoada', 'darkfiresprite', 1), ('terra_amaldicoada', 'darkbushmage', 1), ('terra_amaldicoada', 'flesh_warlock', 1),
  ('lich_inferno', 'cultist', 0), ('lich_inferno', 'cursedcultist', 0), ('lich_inferno', 'darkmage', 0), ('lich_inferno', 'skeletonmage', 0), ('lich_inferno', 'vampire', 0), ('lich_inferno', 'vampirenoble', 0)
  ) as v(stage, monster, quantity)
  join home_location l on l.game_key = v.stage
  join home_monster m on m.game_key = v.monster
 where not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 4. What they drop. The families of 030 are here too: some of them now live in
-- stages of other levels, and get the items of those levels.
create temp table carries (race text, item_type text, vocation text) on commit drop;
insert into carries values
('skeleton', 'sword', null), ('skeleton', 'axe', null), ('skeleton', 'club', null), ('skeleton', 'shield', null), ('skeleton', 'body', 'knight'), ('skeleton', 'head', 'knight'), ('skeleton', 'legs', 'knight'), ('skeleton', 'boots', 'knight'),
  ('bushmage', 'wand', null), ('bushmage', 'rod', null), ('bushmage', 'spellbook', null), ('bushmage', 'body', 'sorcerer'), ('bushmage', 'head', 'sorcerer'), ('bushmage', 'legs', 'sorcerer'), ('bushmage', 'boots', 'sorcerer'), ('bushmage', 'body', 'druid'), ('bushmage', 'head', 'druid'), ('bushmage', 'legs', 'druid'), ('bushmage', 'boots', 'druid'),
  ('bushsniper', 'distance', null), ('bushsniper', 'ammo', null), ('bushsniper', 'body', 'paladin'), ('bushsniper', 'head', 'paladin'), ('bushsniper', 'legs', 'paladin'), ('bushsniper', 'boots', 'paladin'),
  ('poisonslime', 'ring', null), ('poisonslime', 'boots', null), ('poisonslime', 'amulet', null),
  ('firesprite', 'amulet', null), ('firesprite', 'wand', null), ('firesprite', 'head', null),
  ('electricsprite', 'ring', null), ('electricsprite', 'trinket', null), ('electricsprite', 'rod', null), ('electricsprite', 'legs', null),
  ('bossenemy', 'amulet', null), ('bossenemy', 'ring', null), ('bossenemy', 'shield', null), ('bossenemy', 'spellbook', null), ('bossenemy', 'trinket', null),
  ('mummy', 'amulet', null), ('mummy', 'ring', null), ('mummy', 'legs', null), ('mummy', 'body', null),
  ('wizard', 'wand', null), ('wizard', 'rod', null), ('wizard', 'spellbook', null),
  ('orc', 'sword', null), ('orc', 'axe', null), ('orc', 'club', null), ('orc', 'shield', null),
  ('bat', 'boots', null), ('bat', 'ring', null),
  ('demon', 'sword', null), ('demon', 'amulet', null), ('demon', 'head', null),
  ('blood', 'distance', null), ('blood', 'ammo', null),
  ('cultist', 'club', null), ('cultist', 'spellbook', null), ('cultist', 'amulet', null), ('cultist', 'body', 'sorcerer'), ('cultist', 'head', 'sorcerer'), ('cultist', 'legs', 'sorcerer'), ('cultist', 'boots', 'sorcerer'),
  ('cursedcultist', 'wand', null), ('cursedcultist', 'rod', null), ('cursedcultist', 'amulet', null), ('cursedcultist', 'body', 'druid'), ('cursedcultist', 'head', 'druid'), ('cursedcultist', 'legs', 'druid'), ('cursedcultist', 'boots', 'druid'),
  ('darkmage', 'wand', null), ('darkmage', 'spellbook', null), ('darkmage', 'ring', null), ('darkmage', 'body', 'sorcerer'), ('darkmage', 'head', 'sorcerer'), ('darkmage', 'legs', 'sorcerer'), ('darkmage', 'boots', 'sorcerer'),
  ('skeletonmage', 'rod', null), ('skeletonmage', 'wand', null), ('skeletonmage', 'shield', null), ('skeletonmage', 'body', 'druid'), ('skeletonmage', 'head', 'druid'), ('skeletonmage', 'legs', 'druid'), ('skeletonmage', 'boots', 'druid'),
  ('vampire', 'sword', null), ('vampire', 'boots', null), ('vampire', 'ring', null),
  ('vampirenoble', 'sword', null), ('vampirenoble', 'amulet', null), ('vampirenoble', 'trinket', null), ('vampirenoble', 'legs', null), ('vampirenoble', 'body', 'knight'), ('vampirenoble', 'head', 'knight'), ('vampirenoble', 'boots', 'knight');

create temp table carries_item (race text, game_key text) on commit drop;
insert into carries_item values
('bushmage', 'potion_mana'), ('bushmage', 'potion_strong_mana'), ('bushmage', 'scroll_xp'),
  ('bushsniper', 'rope'),
  ('poisonslime', 'potion_health'), ('poisonslime', 'potion_strong_health'), ('poisonslime', 'potion_antidote'),
  ('firesprite', 'torch'), ('firesprite', 'scroll_xp'),
  ('electricsprite', 'potion_mana'), ('electricsprite', 'potion_strong_mana'), ('electricsprite', 'scroll_xp'),
  ('bossenemy', 'potion_health'), ('bossenemy', 'potion_mana'), ('bossenemy', 'scroll_xp'),
  ('mummy', 'potion_antidote'),
  ('wizard', 'potion_mana'), ('wizard', 'scroll_xp'),
  ('orc', 'rope'),
  ('bat', 'torch'),
  ('demon', 'scroll_xp'), ('demon', 'potion_health'),
  ('blood', 'potion_health'), ('blood', 'potion_antidote'),
  ('cultist', 'torch'), ('cultist', 'potion_mana'),
  ('cursedcultist', 'potion_strong_mana'), ('cursedcultist', 'scroll_xp'),
  ('darkmage', 'potion_mana'), ('darkmage', 'potion_strong_mana'), ('darkmage', 'scroll_xp'),
  ('skeletonmage', 'potion_strong_mana'), ('skeletonmage', 'scroll_xp'),
  ('vampire', 'potion_health'), ('vampire', 'potion_strong_health'),
  ('vampirenoble', 'potion_strong_health'), ('vampirenoble', 'scroll_xp');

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
       case when m.race = 'boss'
            then case i.rarity when 'uncommon' then 25 when 'rare' then 25 when 'epic' then 15 when 'legendary' then 4 else 1 end
            else case i.rarity when 'common' then 50 when 'uncommon' then 25 when 'rare' then 10 when 'epic' then 3 when 'legendary' then 0.6 else 1 end
       end,
       1, 1,
       0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  from home_monster m
  join home_item i on i.game_key is not null and i.status and i.item_type not in ('material', 'backpack')
 where m.game_key is not null
   and (m.race = 'boss' or exists (select 1 from carries k where k.race = m.race))
   and case when m.race = 'boss' then coalesce(i.rarity, 'common') <> 'common'
       else exists (select 1 from carries_item k where k.race = m.race and k.game_key = i.game_key)
         or exists (select 1 from carries c where c.race = m.race and c.item_type = i.item_type
              and (c.vocation is null or coalesce(i.equipment_vocation, '') = '' or i.equipment_vocation like '%' || c.vocation || '%'))
       end
   and exists (
     select 1 from home_locationmonster lm join home_location l on l.id = lm.location_id
      where lm.monster_id = m.id and l.game_key is not null
        and greatest(i.level_to_use, 1) between
            greatest(l.level_requirement, 1) - case when m.race = 'boss' then 5 else 15 end
        and greatest(l.level_requirement, 1) + case when m.race = 'boss' then 10 else 3 end)
on conflict (item_id, monster_id) do nothing;

-- 5. Every monster must have something to drop in every stage it lives in.
do $$
declare
  missing text;
begin
  select string_agg(l.game_key || '/' || m.game_key, ', ') into missing
    from home_location l
    join home_locationmonster lm on lm.location_id = l.id and lm.quantity > 0
    join home_monster m on m.id = lm.monster_id
   where l.game_key is not null and m.game_key is not null and not exists (
     select 1 from home_monsterloot x join home_item i on i.id = x.item_id
      where x.monster_id = m.id and greatest(i.level_to_use, 1) between
            greatest(l.level_requirement, 1) - case when m.race = 'boss' then 5 else 15 end
        and greatest(l.level_requirement, 1) + case when m.race = 'boss' then 10 else 3 end);
  if missing is not null then
    raise exception '031: nothing to drop for %', missing;
  end if;
end $$;
