-- 048: six monsters with drawings of their own (three slimes, the stone golem and
-- two jackals) in stages that already exist, where they live and what each drops,
-- by the same rules as 045. Three bosses of the game (rows of 027) got drawings of
-- their own and another name: their key stays, so nothing linked to them changes.
set local lock_timeout = '10s';

-- 1. The monsters.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
select v.game_key, v.name, v.health, v.attack, null, v.experience, v.game_key, v.description, true
  from (values
  ('bubbleslime', 'Slime Borbulhante', 340, 17, 125, 'Ri de tudo. Quem ri junto leva um jato de água na cara.'),
  ('bloodslime', 'Slime de Sangue', 1450, 44, 540, 'Ninguém sabe de quem era o sangue. Ele também não, mas procura mais.'),
  ('knightslime', 'Slime Cavaleiro', 620, 24, 230, 'Achou a armadura vazia, entrou e passou a exigir ser chamado de senhor.'),
  ('stonegolem', 'Golem de Pedra', 1500, 34, 555, 'Ficou tanto tempo parado que criou musgo. Agora está de mau humor.'),
  ('jackal', 'Chacal do Deserto', 220, 14, 80, 'Segue as caravanas de longe e conta quantos ainda estão de pé.'),
  ('shadowjackal', 'Chacal das Tumbas', 1000, 34, 370, 'Ganhou a armadura para guardar uma tumba. Nunca disseram qual.')
  ) as v(game_key, name, health, attack, experience, description)
on conflict (game_key) where game_key is not null do nothing;

-- 2. Where they live.
insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from (values
  ('oasis_das_dunas', 'jackal'),
  ('porto_naufragado', 'bubbleslime'),
  ('poison_swamp', 'bubbleslime'),
  ('nave_da_catedral', 'knightslime'),
  ('claustro_dos_monges', 'knightslime'),
  ('forgotten_crypt', 'bloodslime'),
  ('forgotten_crypt', 'shadowjackal'),
  ('catedral_profanada', 'bloodslime'),
  ('terra_amaldicoada', 'bloodslime'),
  ('terra_dos_mortos', 'shadowjackal'),
  ('salao_das_estatuas', 'stonegolem'),
  ('mina_abandonada', 'stonegolem'),
  ('templo_em_ruinas', 'shadowjackal'),
  ('templo_em_ruinas', 'stonegolem')
  ) as v(stage, monster)
  join home_location l on l.game_key = v.stage
  join home_monster m on m.game_key = v.monster
 where not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 3. What they drop.
create temp table carries (race text, item_type text, vocation text) on commit drop;
insert into carries values
  ('bubbleslime', 'rod', null), ('bubbleslime', 'wand', null), ('bubbleslime', 'ammo', null), ('bubbleslime', 'ring', null), ('bubbleslime', 'head', 'druid'), ('bubbleslime', 'body', 'druid'), ('bubbleslime', 'legs', 'druid'), ('bubbleslime', 'boots', 'druid'),
  ('bloodslime', 'wand', null), ('bloodslime', 'spellbook', null), ('bloodslime', 'amulet', null), ('bloodslime', 'ring', null), ('bloodslime', 'trinket', null), ('bloodslime', 'head', 'sorcerer'), ('bloodslime', 'body', 'sorcerer'), ('bloodslime', 'legs', 'sorcerer'), ('bloodslime', 'boots', 'sorcerer'),
  ('knightslime', 'sword', null), ('knightslime', 'shield', null), ('knightslime', 'amulet', null), ('knightslime', 'head', 'knight'), ('knightslime', 'body', 'knight'), ('knightslime', 'legs', 'knight'), ('knightslime', 'boots', 'knight'),
  ('stonegolem', 'club', null), ('stonegolem', 'axe', null), ('stonegolem', 'shield', null), ('stonegolem', 'trinket', null), ('stonegolem', 'head', 'knight'), ('stonegolem', 'body', 'knight'), ('stonegolem', 'legs', 'knight'), ('stonegolem', 'boots', 'knight'),
  ('jackal', 'distance', null), ('jackal', 'ammo', null), ('jackal', 'amulet', null), ('jackal', 'legs', null), ('jackal', 'boots', null),
  ('shadowjackal', 'sword', null), ('shadowjackal', 'distance', null), ('shadowjackal', 'ammo', null), ('shadowjackal', 'amulet', null), ('shadowjackal', 'ring', null), ('shadowjackal', 'head', 'paladin'), ('shadowjackal', 'body', 'paladin'), ('shadowjackal', 'legs', 'paladin'), ('shadowjackal', 'boots', 'paladin');

create temp table carries_item (race text, game_key text) on commit drop;
insert into carries_item values
  ('bubbleslime', 'potion_mana'), ('bubbleslime', 'rope'),
  ('bloodslime', 'potion_strong_mana'), ('bloodslime', 'scroll_xp'),
  ('knightslime', 'potion_health'), ('knightslime', 'torch'),
  ('stonegolem', 'potion_strong_health'), ('stonegolem', 'torch'),
  ('jackal', 'potion_health'), ('jackal', 'rope'),
  ('shadowjackal', 'potion_strong_health'), ('shadowjackal', 'scroll_xp');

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
    raise exception '048: nothing to drop for %', missing;
  end if;
end $$;

-- 5. The bosses with another name.
update home_monster m set name = v.name, description = v.description
  from (values
  ('ash_phoenix', 'Fênix de Cinzas', 'Titã de Fogo e Gelo', 'Metade dele queimou o campo e a outra metade tentou apagar. As duas ainda discutem de quem é a culpa, e o fogo sempre volta a acender e cura as feridas.'),
  ('spore_queen', 'Rainha dos Esporos', 'Ancião do Bosque', 'Os cogumelos cresceram em volta dele enquanto dormia, e agora ele cuida de cada um. Solta esporos que envenenam e fecha as próprias feridas com seiva.'),
  ('storm_griffin', 'Grifo da Tempestade', 'Senhor da Tempestade', 'Quatro braços, nenhum pé no chão. Nasceu da primeira nuvem que bateu na cidadela, e os raios não o ferem porque são parte dele.')
  ) as v(game_key, before, name, description)
 where m.game_key = v.game_key and m.name = v.before;
update home_location l set description = replace(l.description, v.before, v.name)
  from (values
  ('campo_de_cinzas', 'Fênix de Cinzas', 'Titã de Fogo e Gelo'),
  ('bosque_dos_cogumelos', 'Rainha dos Esporos', 'Ancião do Bosque'),
  ('cidadela_celeste', 'Grifo da Tempestade', 'Senhor da Tempestade')
  ) as v(game_key, before, name)
 where l.game_key = v.game_key;
