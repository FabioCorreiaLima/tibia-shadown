-- 046: the dwarf fortress, its boss, who lives there and what each drops at its
-- level. Only new rows in home_location, home_monster, home_locationmonster and
-- home_monsterloot, by the same rules as 030, 031 and 045.
set local lock_timeout = '10s';

-- 1. The stage, after the others.
insert into home_location (game_key, name, description, level_requirement, pos, city_id, image, pvp, temple, status)
values ('fortaleza_dos_anoes', 'Fortaleza dos Anões', 'Salões de pedra e ouro em volta de um rio de lava, com forjas, tesouro e banquete. Chefe: Rei Durgan.', 110,
        (select coalesce(max(pos), 0) from home_location where game_key is not null) + 1,
        (select min(id) from home_city where name = 'Shadown'), null, false, false, true)
on conflict (game_key) where game_key is not null do nothing;

-- 2. The boss.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
values ('dwarf_king', 'Rei Durgan', 16500, null, 15, 16800, 'boss', 'Mandou fundir todo o ouro do tesouro para fazer a própria armadura. Desde então ninguém entra no salão sem que ele pense que é ladrão.', true)
on conflict (game_key) where game_key is not null do nothing;

-- 3. Who lives there.
insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from home_location l
  join home_monster m on m.game_key in ('dwarfsoldier', 'dwarfwarrior', 'dwarfgeomancer', 'forgedwarf', 'lavabehemoth', 'firesprite', 'dwarf_king')
 where l.game_key = 'fortaleza_dos_anoes'
   and not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 4. What they drop: the same as in 030 and 045, now of this level too.
create temp table carries (race text, item_type text, vocation text) on commit drop;
insert into carries values
  ('dwarfsoldier', 'sword', null), ('dwarfsoldier', 'shield', null), ('dwarfsoldier', 'head', 'knight'), ('dwarfsoldier', 'body', 'knight'), ('dwarfsoldier', 'legs', 'knight'), ('dwarfsoldier', 'boots', 'knight'),
  ('dwarfwarrior', 'axe', null), ('dwarfwarrior', 'club', null), ('dwarfwarrior', 'shield', null), ('dwarfwarrior', 'head', 'knight'), ('dwarfwarrior', 'body', 'knight'), ('dwarfwarrior', 'legs', 'knight'), ('dwarfwarrior', 'boots', 'knight'),
  ('dwarfgeomancer', 'rod', null), ('dwarfgeomancer', 'wand', null), ('dwarfgeomancer', 'spellbook', null), ('dwarfgeomancer', 'amulet', null), ('dwarfgeomancer', 'ring', null), ('dwarfgeomancer', 'head', 'druid'), ('dwarfgeomancer', 'body', 'druid'), ('dwarfgeomancer', 'legs', 'druid'), ('dwarfgeomancer', 'boots', 'druid'),
  ('forgedwarf', 'club', null), ('forgedwarf', 'axe', null), ('forgedwarf', 'shield', null), ('forgedwarf', 'trinket', null), ('forgedwarf', 'head', 'knight'), ('forgedwarf', 'body', 'knight'), ('forgedwarf', 'legs', 'knight'), ('forgedwarf', 'boots', 'knight'),
  ('lavabehemoth', 'axe', null), ('lavabehemoth', 'club', null), ('lavabehemoth', 'wand', null), ('lavabehemoth', 'amulet', null), ('lavabehemoth', 'ring', null), ('lavabehemoth', 'head', 'sorcerer'), ('lavabehemoth', 'body', 'sorcerer'), ('lavabehemoth', 'legs', 'knight'), ('lavabehemoth', 'boots', 'knight'),
  ('firesprite', 'wand', null), ('firesprite', 'amulet', null), ('firesprite', 'head', null);

create temp table carries_item (race text, game_key text) on commit drop;
insert into carries_item values
  ('dwarfsoldier', 'potion_health'), ('dwarfsoldier', 'rope'),
  ('dwarfwarrior', 'potion_health'), ('dwarfwarrior', 'torch'),
  ('dwarfgeomancer', 'potion_mana'), ('dwarfgeomancer', 'torch'),
  ('forgedwarf', 'potion_strong_health'), ('forgedwarf', 'torch'),
  ('lavabehemoth', 'potion_strong_health'), ('lavabehemoth', 'scroll_xp'),
  ('firesprite', 'scroll_xp'), ('firesprite', 'torch');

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
 where l.game_key = 'fortaleza_dos_anoes'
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
   where l.game_key = 'fortaleza_dos_anoes' and not exists (
     select 1 from home_monsterloot x join home_item i on i.id = x.item_id
      where x.monster_id = m.id and greatest(i.level_to_use, 1) between
            l.level_requirement - case when m.race = 'boss' then 5 else 15 end
        and l.level_requirement + case when m.race = 'boss' then 10 else 3 end);
  if missing is not null then
    raise exception '046: nothing to drop for %', missing;
  end if;
end $$;
