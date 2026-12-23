-- 047: the orc camp, its boss, who lives there and what each drops at its
-- level. Only new rows in home_location, home_monster, home_locationmonster and
-- home_monsterloot, by the same rules as 043 and 045.
set local lock_timeout = '10s';

-- 1. The stage, after the others.
insert into home_location (game_key, name, description, level_requirement, pos, city_id, image, pvp, temple, status)
values ('acampamento_orc', 'Acampamento Orc', 'Tendas de couro e fogueiras atrás de uma paliçada, com tambores de guerra e jaulas. Chefe: Chefe Urzok.', 28,
        (select coalesce(max(pos), 0) from home_location where game_key is not null) + 1,
        (select min(id) from home_city where name = 'Shadown'), null, false, false, true)
on conflict (game_key) where game_key is not null do nothing;

-- 2. The boss.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
values ('orc_chief', 'Chefe Urzok', 5200, null, 9, 3600, 'boss', 'Ganhou o trono no grito e nunca mais baixou a voz. Pinta a armadura de vermelho a cada batalha para ninguém saber qual sangue é dele.', true)
on conflict (game_key) where game_key is not null do nothing;

-- 3. Who lives there.
insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from home_location l
  join home_monster m on m.game_key in ('orcwarrior', 'orcarcher', 'orcshaman', 'fireorcshaman', 'fireorcknight', 'shadowwolf', 'orc_chief')
 where l.game_key = 'acampamento_orc'
   and not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 4. What they drop: the same as in 043 and 045, now of this level too.
create temp table carries (race text, item_type text, vocation text) on commit drop;
insert into carries values
  ('orcwarrior', 'axe', null), ('orcwarrior', 'club', null), ('orcwarrior', 'shield', null), ('orcwarrior', 'head', 'knight'), ('orcwarrior', 'body', 'knight'), ('orcwarrior', 'legs', 'knight'), ('orcwarrior', 'boots', 'knight'),
  ('orcarcher', 'distance', null), ('orcarcher', 'ammo', null), ('orcarcher', 'head', 'paladin'), ('orcarcher', 'body', 'paladin'), ('orcarcher', 'legs', 'paladin'), ('orcarcher', 'boots', 'paladin'),
  ('orcshaman', 'wand', null), ('orcshaman', 'rod', null), ('orcshaman', 'spellbook', null), ('orcshaman', 'amulet', null), ('orcshaman', 'trinket', null), ('orcshaman', 'head', 'sorcerer'), ('orcshaman', 'body', 'sorcerer'), ('orcshaman', 'legs', 'druid'), ('orcshaman', 'boots', 'druid'),
  ('fireorcknight', 'sword', null), ('fireorcknight', 'shield', null), ('fireorcknight', 'ring', null), ('fireorcknight', 'head', 'knight'), ('fireorcknight', 'body', 'knight'), ('fireorcknight', 'legs', 'knight'), ('fireorcknight', 'boots', 'knight'),
  ('fireorcshaman', 'wand', null), ('fireorcshaman', 'rod', null), ('fireorcshaman', 'spellbook', null), ('fireorcshaman', 'amulet', null), ('fireorcshaman', 'trinket', null), ('fireorcshaman', 'head', 'sorcerer'), ('fireorcshaman', 'body', 'druid'), ('fireorcshaman', 'legs', 'sorcerer'), ('fireorcshaman', 'boots', 'druid'),
  ('shadowwolf', 'boots', null), ('shadowwolf', 'legs', null), ('shadowwolf', 'amulet', null), ('shadowwolf', 'ring', null), ('shadowwolf', 'distance', null);

create temp table carries_item (race text, game_key text) on commit drop;
insert into carries_item values
  ('orcwarrior', 'potion_health'), ('orcwarrior', 'torch'),
  ('orcarcher', 'potion_health'), ('orcarcher', 'rope'),
  ('orcshaman', 'potion_mana'), ('orcshaman', 'potion_strong_mana'),
  ('fireorcknight', 'potion_strong_health'), ('fireorcknight', 'torch'),
  ('fireorcshaman', 'potion_strong_mana'), ('fireorcshaman', 'scroll_xp'),
  ('shadowwolf', 'potion_health');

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
 where l.game_key = 'acampamento_orc'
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
   where l.game_key = 'acampamento_orc' and not exists (
     select 1 from home_monsterloot x join home_item i on i.id = x.item_id
      where x.monster_id = m.id and greatest(i.level_to_use, 1) between
            l.level_requirement - case when m.race = 'boss' then 5 else 15 end
        and l.level_requirement + case when m.race = 'boss' then 10 else 3 end);
  if missing is not null then
    raise exception '047: nothing to drop for %', missing;
  end if;
end $$;
