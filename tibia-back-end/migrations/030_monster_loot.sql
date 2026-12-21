-- 030: what each monster drops, in the site's home_monsterloot.
-- A list follows the monster's family (race): skeletons carry swords and
-- shields, mages wands and robes, archers bows and arrows... A stage's boss has
-- the best items around its stage, never common ones.
-- drop_chance is a weight: how often this item comes out compared with the
-- others of the same list. The level of the stage still decides which items of
-- the list can fall there; the server uses the same ranges as this file
-- (LOOT_RULES in player-items.service.ts). Lists only hold items that can fall
-- in some stage where the monster lives.
set local lock_timeout = '10s';

-- 1. The six monsters of Inferno de Lich that were missing.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, status)
select v.game_key, v.name, v.health, null, null, null, v.race, true
  from (values
  ('mummy', 'Múmia', 200, 'mummy'),
  ('wizard', 'Mago', 400, 'wizard'),
  ('orc', 'Orc', 360, 'orc'),
  ('bat', 'Morcego', 600, 'bat'),
  ('demon', 'Demônio', 680, 'demon'),
  ('bloodmonster', 'Monstro de Sangue', 1040, 'blood')
  ) as v(game_key, name, health, race)
on conflict (game_key) where game_key is not null do nothing;

-- The elemental creatures only pass by there now and then, so no drop of that
-- stage waits for one: quantity 0.
update home_locationmonster lm set quantity = 0
  from home_location l, home_monster m
 where l.id = lm.location_id and m.id = lm.monster_id and l.game_key = 'lich_inferno'
   and m.race <> 'boss' and m.game_key is not null
   and m.race not in ('mummy', 'wizard', 'orc', 'bat', 'demon', 'blood');

insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from home_location l join home_monster m
    on m.game_key in ('mummy', 'wizard', 'orc', 'bat', 'demon', 'bloodmonster')
 where l.game_key = 'lich_inferno'
   and not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 2. What each family carries: a type of item, and for clothes whose they are
-- (items of no vocation suit anyone).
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
  ('blood', 'distance', null), ('blood', 'ammo', null);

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
  ('blood', 'potion_health'), ('blood', 'potion_antidote');

-- 3. The lists.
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

-- 4. Every monster must have something to drop in every stage it lives in.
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
    raise exception '030: nothing to drop for %', missing;
  end if;
end $$;
