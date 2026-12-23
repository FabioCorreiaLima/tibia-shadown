-- 049: the sunken temple, its boss, five monsters with drawings of their own,
-- who lives there and what each drops at its level. Only new rows in home_location,
-- home_monster, home_locationmonster and home_monsterloot, by the same rules as
-- 043 and 045.
set local lock_timeout = '10s';

-- 1. The stage, after the others.
insert into home_location (game_key, name, description, level_requirement, pos, city_id, image, pvp, temple, status)
values ('templo_submerso', 'Templo Submerso', 'Salões de mosaico e coral ligados por pontes sobre o abismo, à luz de pérolas gigantes. Chefe: Rei Afogado.', 130,
        (select coalesce(max(pos), 0) from home_location where game_key is not null) + 1,
        (select min(id) from home_city where name = 'Shadown'), null, false, false, true)
on conflict (game_key) where game_key is not null do nothing;

-- 2. The boss and the monsters.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
values
  ('drowned_king', 'Rei Afogado', 19400, null, 15, 21200, 'boss', 'Mandou o mar recuar e o mar não obedeceu. Continua no trono, esperando as águas pedirem desculpa.', true),
  ('fishman', 'Homem-Peixe', 1250, 42, null, 460, 'fishman', 'Guarda pontes que ninguém atravessa há séculos. Leva o serviço muito a sério.', true),
  ('coralcrab', 'Caranguejo de Coral', 1400, 36, null, 520, 'coralcrab', 'O coral cresceu nas costas dele sem pedir licença. Agora ele cobra aluguel de quem chega perto.', true),
  ('tidepriestess', 'Sacerdotisa das Marés', 1000, 46, null, 370, 'tidepriestess', 'Reza para o mar todos os dias. O mar responde, e nunca é boa notícia para as visitas.', true),
  ('hammerhead', 'Tubarão-Martelo', 2100, 48, null, 780, 'hammerhead', 'Perguntaram onde estava o martelo. Foi a última pergunta deles.', true),
  ('abyssshark', 'Tubarão do Abismo', 1150, 46, null, 425, 'abyssshark', 'Sente uma gota de medo a uma légua de distância. Está sempre com fome e sempre com pressa.', true)
on conflict (game_key) where game_key is not null do nothing;

-- 3. Who lives there.
insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from home_location l
  join home_monster m on m.game_key in ('fishman', 'coralcrab', 'tidepriestess', 'hammerhead', 'abyssshark', 'bubbleslime', 'watersprite', 'drowned_king')
 where l.game_key = 'templo_submerso'
   and not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 4. What they drop: the same as in 043 and 045, now of this level too.
create temp table carries (race text, item_type text, vocation text) on commit drop;
insert into carries values
  ('fishman', 'sword', null), ('fishman', 'axe', null), ('fishman', 'distance', null), ('fishman', 'shield', null), ('fishman', 'head', 'knight'), ('fishman', 'body', 'knight'), ('fishman', 'legs', 'knight'), ('fishman', 'boots', 'knight'),
  ('coralcrab', 'club', null), ('coralcrab', 'shield', null), ('coralcrab', 'ring', null), ('coralcrab', 'trinket', null), ('coralcrab', 'head', 'paladin'), ('coralcrab', 'body', 'paladin'), ('coralcrab', 'legs', 'paladin'), ('coralcrab', 'boots', 'paladin'),
  ('tidepriestess', 'rod', null), ('tidepriestess', 'wand', null), ('tidepriestess', 'spellbook', null), ('tidepriestess', 'amulet', null), ('tidepriestess', 'trinket', null), ('tidepriestess', 'head', 'druid'), ('tidepriestess', 'body', 'druid'), ('tidepriestess', 'legs', 'druid'), ('tidepriestess', 'boots', 'druid'), ('tidepriestess', 'body', 'sorcerer'),
  ('bubbleslime', 'rod', null), ('bubbleslime', 'wand', null), ('bubbleslime', 'ammo', null), ('bubbleslime', 'ring', null), ('bubbleslime', 'head', 'druid'), ('bubbleslime', 'body', 'druid'), ('bubbleslime', 'legs', 'druid'), ('bubbleslime', 'boots', 'druid'),
  ('hammerhead', 'club', null), ('hammerhead', 'axe', null), ('hammerhead', 'shield', null), ('hammerhead', 'amulet', null), ('hammerhead', 'head', 'knight'), ('hammerhead', 'body', 'knight'), ('hammerhead', 'legs', 'knight'), ('hammerhead', 'boots', 'knight'),
  ('abyssshark', 'sword', null), ('abyssshark', 'distance', null), ('abyssshark', 'ammo', null), ('abyssshark', 'amulet', null), ('abyssshark', 'ring', null), ('abyssshark', 'head', 'paladin'), ('abyssshark', 'body', 'paladin'), ('abyssshark', 'legs', 'paladin'), ('abyssshark', 'boots', 'paladin'),
  ('watersprite', 'ring', null), ('watersprite', 'trinket', null), ('watersprite', 'rod', null), ('watersprite', 'legs', null);

create temp table carries_item (race text, game_key text) on commit drop;
insert into carries_item values
  ('fishman', 'potion_strong_health'), ('fishman', 'rope'),
  ('coralcrab', 'potion_strong_health'), ('coralcrab', 'torch'),
  ('tidepriestess', 'potion_strong_mana'), ('tidepriestess', 'scroll_xp'),
  ('bubbleslime', 'potion_mana'), ('bubbleslime', 'rope'),
  ('hammerhead', 'potion_strong_health'), ('hammerhead', 'torch'),
  ('abyssshark', 'potion_strong_health'), ('abyssshark', 'scroll_xp'),
  ('watersprite', 'potion_mana'), ('watersprite', 'potion_strong_mana');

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
  from home_location l
  join home_locationmonster lm on lm.location_id = l.id
  join home_monster m on m.id = lm.monster_id
  join home_item i on i.game_key is not null and i.status and i.item_type not in ('material', 'backpack')
 where l.game_key = 'templo_submerso'
   and case when m.race = 'boss'
       then coalesce(i.rarity, 'common') <> 'common'
            and greatest(i.level_to_use, 1) between l.level_requirement - 5 and l.level_requirement + 10
       else greatest(i.level_to_use, 1) between l.level_requirement - 15 and l.level_requirement + 3
            and (exists (select 1 from carries_item k where k.race = m.game_key and k.game_key = i.game_key)
              or exists (select 1 from carries c where c.race = m.game_key and c.item_type = i.item_type
                   and (c.vocation is null or coalesce(i.equipment_vocation, '') = '' or i.equipment_vocation like '%' || c.vocation || '%')))
       end
on conflict (item_id, monster_id) do nothing;

-- 5. Each must have something to drop here.
do $$
declare
  missing text;
begin
  select string_agg(m.game_key, ', ') into missing
    from home_location l
    join home_locationmonster lm on lm.location_id = l.id
    join home_monster m on m.id = lm.monster_id
   where l.game_key = 'templo_submerso' and not exists (
     select 1 from home_monsterloot x join home_item i on i.id = x.item_id
      where x.monster_id = m.id and greatest(i.level_to_use, 1) between
            l.level_requirement - case when m.race = 'boss' then 5 else 15 end
        and l.level_requirement + case when m.race = 'boss' then 10 else 3 end);
  if missing is not null then
    raise exception '049: nothing to drop for %', missing;
  end if;
end $$;
