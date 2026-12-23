-- 045: eighteen monsters with drawings of their own (polar bears, orcs, dwarves,
-- elves, the giant ant, the lava behemoth and the abyss demon), where they live
-- and what each drops. Only new rows in home_monster, home_locationmonster and
-- home_monsterloot, by the same rules as 043.
set local lock_timeout = '10s';

-- 1. The monsters.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
select v.game_key, v.name, v.health, v.attack, null, v.experience, v.game_key, v.description, true
  from (values
  ('frostbear', 'Urso Guerreiro Polar', 900, 28, 330, 'O machado é de gelo e nunca derreteu na mão dele.'),
  ('frostshaman', 'Urso Xamã Polar', 750, 26, 280, 'Conversa com a nevasca, e ela costuma responder.'),
  ('frostrider', 'Ginete do Dragão de Gelo', 1700, 34, 630, 'Ninguém sabe qual dos dois manda. Os dois mordem.'),
  ('orcwarrior', 'Orc Guerreiro', 950, 32, 350, 'Mastiga pedra para afiar os dentes e usa o escudo de travesseiro.'),
  ('orcarcher', 'Orc Arqueiro', 700, 29, 260, 'Conta as flechas em voz alta e sempre erra a conta. O alvo, nunca.'),
  ('orcshaman', 'Orc Xamã', 800, 31, 300, 'Usa o crânio do antigo xamã. Diz que ele ainda dá conselhos.'),
  ('fireorcknight', 'Orc Cavaleiro de Fogo', 1700, 46, 630, 'A armadura saiu da forja e ele nunca deixou esfriar.'),
  ('fireorcshaman', 'Orc Xamã de Fogo', 1400, 44, 520, 'Guarda brasas no cinto para o caso de o vulcão apagar.'),
  ('dwarfsoldier', 'Anão Soldado', 900, 30, 330, 'A mochila pesa mais que ele. Dentro só tem cerveja.'),
  ('dwarfwarrior', 'Anão Guerreiro', 1000, 32, 370, 'Chama o machado pelo nome e briga com quem erra a pronúncia.'),
  ('dwarfgeomancer', 'Anão Geomante', 800, 31, 300, 'Pede licença à pedra antes de jogar a pedra em alguém.'),
  ('forgedwarf', 'Anão da Forja', 1800, 46, 660, 'Bate na bigorna, na lava e em visita, sempre com o mesmo martelo.'),
  ('lavabehemoth', 'Behemoth de Lava', 2600, 45, 960, 'Quando ele se coça, abre um vulcão novo.'),
  ('abyssdemon', 'Demônio do Abismo', 2200, 42, 820, 'O brilho no peito é tudo o que ele já engoliu e ainda não apagou.'),
  ('elfraider', 'Elfo Bárbaro', 900, 30, 330, 'Trocou o arco por dois machados. A família finge que não conhece.'),
  ('frostelf', 'Elfo do Gelo', 850, 27, 310, 'A trança congelou no inverno passado e ele achou que combinava.'),
  ('frostlancer', 'Lanceiro do Gelo', 1300, 31, 480, 'O cavalo escolhe o alvo. Ele só segura a lança.'),
  ('giantant', 'Formiga Gigante', 320, 16, 120, 'Carrega dez vezes o próprio peso. Você pesa bem menos que isso.')
  ) as v(game_key, name, health, attack, experience, description)
on conflict (game_key) where game_key is not null do nothing;

-- 2. Where they live.
insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from (values
  ('ice_caverns', 'frostbear'),
  ('ice_caverns', 'frostshaman'),
  ('ice_caverns', 'frostrider'),
  ('caverna_de_cristal', 'frostbear'),
  ('caverna_de_cristal', 'frostshaman'),
  ('caverna_de_cristal', 'frostrider'),
  ('ancient_ruins', 'orcwarrior'),
  ('ancient_ruins', 'orcarcher'),
  ('ancient_ruins', 'orcshaman'),
  ('bosque_das_ruinas', 'orcwarrior'),
  ('bosque_das_ruinas', 'orcarcher'),
  ('bosque_das_ruinas', 'orcshaman'),
  ('mina_abandonada', 'dwarfsoldier'),
  ('mina_abandonada', 'dwarfwarrior'),
  ('mina_abandonada', 'dwarfgeomancer'),
  ('forja_vulcanica', 'fireorcknight'),
  ('forja_vulcanica', 'fireorcshaman'),
  ('campo_de_cinzas', 'fireorcknight'),
  ('campo_de_cinzas', 'fireorcshaman'),
  ('salao_das_estatuas', 'dwarfsoldier'),
  ('salao_das_estatuas', 'dwarfwarrior'),
  ('salao_das_estatuas', 'dwarfgeomancer'),
  ('forja_vulcanica', 'forgedwarf'),
  ('forja_vulcanica', 'lavabehemoth'),
  ('campo_de_cinzas', 'lavabehemoth'),
  ('catedral_profanada', 'abyssdemon'),
  ('terra_amaldicoada', 'abyssdemon'),
  ('ice_caverns', 'frostelf'),
  ('ice_caverns', 'frostlancer'),
  ('cidadela_celeste', 'frostelf'),
  ('cidadela_celeste', 'frostlancer'),
  ('bosque_das_ruinas', 'elfraider'),
  ('bosque_dos_cogumelos', 'elfraider'),
  ('bosque_dos_cogumelos', 'giantant'),
  ('oasis_das_dunas', 'giantant')
  ) as v(stage, monster)
  join home_location l on l.game_key = v.stage
  join home_monster m on m.game_key = v.monster
 where not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 3. What they drop.
create temp table carries (race text, item_type text, vocation text) on commit drop;
insert into carries values
  ('frostbear', 'axe', null), ('frostbear', 'shield', null), ('frostbear', 'head', 'knight'), ('frostbear', 'body', 'knight'), ('frostbear', 'legs', 'knight'), ('frostbear', 'boots', 'knight'),
  ('frostshaman', 'rod', null), ('frostshaman', 'wand', null), ('frostshaman', 'spellbook', null), ('frostshaman', 'amulet', null), ('frostshaman', 'head', 'druid'), ('frostshaman', 'body', 'druid'), ('frostshaman', 'legs', 'sorcerer'), ('frostshaman', 'boots', 'sorcerer'),
  ('frostrider', 'axe', null), ('frostrider', 'distance', null), ('frostrider', 'ammo', null), ('frostrider', 'ring', null), ('frostrider', 'trinket', null), ('frostrider', 'head', 'paladin'), ('frostrider', 'body', 'paladin'),
  ('orcwarrior', 'axe', null), ('orcwarrior', 'club', null), ('orcwarrior', 'shield', null), ('orcwarrior', 'head', 'knight'), ('orcwarrior', 'body', 'knight'), ('orcwarrior', 'legs', 'knight'), ('orcwarrior', 'boots', 'knight'),
  ('orcarcher', 'distance', null), ('orcarcher', 'ammo', null), ('orcarcher', 'head', 'paladin'), ('orcarcher', 'body', 'paladin'), ('orcarcher', 'legs', 'paladin'), ('orcarcher', 'boots', 'paladin'),
  ('orcshaman', 'wand', null), ('orcshaman', 'rod', null), ('orcshaman', 'spellbook', null), ('orcshaman', 'amulet', null), ('orcshaman', 'trinket', null), ('orcshaman', 'head', 'sorcerer'), ('orcshaman', 'body', 'sorcerer'), ('orcshaman', 'legs', 'druid'), ('orcshaman', 'boots', 'druid'),
  ('fireorcknight', 'sword', null), ('fireorcknight', 'shield', null), ('fireorcknight', 'ring', null), ('fireorcknight', 'head', 'knight'), ('fireorcknight', 'body', 'knight'), ('fireorcknight', 'legs', 'knight'), ('fireorcknight', 'boots', 'knight'),
  ('fireorcshaman', 'wand', null), ('fireorcshaman', 'rod', null), ('fireorcshaman', 'spellbook', null), ('fireorcshaman', 'amulet', null), ('fireorcshaman', 'trinket', null), ('fireorcshaman', 'head', 'sorcerer'), ('fireorcshaman', 'body', 'druid'), ('fireorcshaman', 'legs', 'sorcerer'), ('fireorcshaman', 'boots', 'druid'),
  ('dwarfsoldier', 'sword', null), ('dwarfsoldier', 'shield', null), ('dwarfsoldier', 'head', 'knight'), ('dwarfsoldier', 'body', 'knight'), ('dwarfsoldier', 'legs', 'knight'), ('dwarfsoldier', 'boots', 'knight'),
  ('dwarfwarrior', 'axe', null), ('dwarfwarrior', 'club', null), ('dwarfwarrior', 'shield', null), ('dwarfwarrior', 'head', 'knight'), ('dwarfwarrior', 'body', 'knight'), ('dwarfwarrior', 'legs', 'knight'), ('dwarfwarrior', 'boots', 'knight'),
  ('dwarfgeomancer', 'rod', null), ('dwarfgeomancer', 'wand', null), ('dwarfgeomancer', 'spellbook', null), ('dwarfgeomancer', 'amulet', null), ('dwarfgeomancer', 'ring', null), ('dwarfgeomancer', 'head', 'druid'), ('dwarfgeomancer', 'body', 'druid'), ('dwarfgeomancer', 'legs', 'druid'), ('dwarfgeomancer', 'boots', 'druid'),
  ('forgedwarf', 'club', null), ('forgedwarf', 'axe', null), ('forgedwarf', 'shield', null), ('forgedwarf', 'trinket', null), ('forgedwarf', 'head', 'knight'), ('forgedwarf', 'body', 'knight'), ('forgedwarf', 'legs', 'knight'), ('forgedwarf', 'boots', 'knight'),
  ('lavabehemoth', 'axe', null), ('lavabehemoth', 'club', null), ('lavabehemoth', 'wand', null), ('lavabehemoth', 'amulet', null), ('lavabehemoth', 'ring', null), ('lavabehemoth', 'head', 'sorcerer'), ('lavabehemoth', 'body', 'sorcerer'), ('lavabehemoth', 'legs', 'knight'), ('lavabehemoth', 'boots', 'knight'),
  ('abyssdemon', 'sword', null), ('abyssdemon', 'distance', null), ('abyssdemon', 'spellbook', null), ('abyssdemon', 'amulet', null), ('abyssdemon', 'ring', null), ('abyssdemon', 'trinket', null), ('abyssdemon', 'head', 'paladin'), ('abyssdemon', 'body', 'knight'), ('abyssdemon', 'legs', 'paladin'), ('abyssdemon', 'boots', 'sorcerer'),
  ('elfraider', 'axe', null), ('elfraider', 'distance', null), ('elfraider', 'ammo', null), ('elfraider', 'amulet', null), ('elfraider', 'head', 'paladin'), ('elfraider', 'body', 'paladin'), ('elfraider', 'legs', 'knight'), ('elfraider', 'boots', 'paladin'),
  ('frostelf', 'axe', null), ('frostelf', 'ring', null), ('frostelf', 'amulet', null), ('frostelf', 'head', 'knight'), ('frostelf', 'body', 'knight'), ('frostelf', 'legs', 'knight'), ('frostelf', 'boots', 'knight'),
  ('frostlancer', 'sword', null), ('frostlancer', 'distance', null), ('frostlancer', 'shield', null), ('frostlancer', 'trinket', null), ('frostlancer', 'head', 'paladin'), ('frostlancer', 'body', 'paladin'), ('frostlancer', 'legs', 'paladin'), ('frostlancer', 'boots', 'paladin'),
  ('giantant', 'ammo', null), ('giantant', 'shield', null), ('giantant', 'ring', null), ('giantant', 'head', null), ('giantant', 'legs', null), ('giantant', 'boots', null);

create temp table carries_item (race text, game_key text) on commit drop;
insert into carries_item values
  ('frostbear', 'potion_health'), ('frostbear', 'torch'),
  ('frostshaman', 'potion_mana'), ('frostshaman', 'potion_strong_mana'),
  ('frostrider', 'potion_strong_health'), ('frostrider', 'scroll_xp'),
  ('orcwarrior', 'potion_health'), ('orcwarrior', 'torch'),
  ('orcarcher', 'potion_health'), ('orcarcher', 'rope'),
  ('orcshaman', 'potion_mana'), ('orcshaman', 'potion_strong_mana'),
  ('fireorcknight', 'potion_strong_health'), ('fireorcknight', 'torch'),
  ('fireorcshaman', 'potion_strong_mana'), ('fireorcshaman', 'scroll_xp'),
  ('dwarfsoldier', 'potion_health'), ('dwarfsoldier', 'rope'),
  ('dwarfwarrior', 'potion_health'), ('dwarfwarrior', 'torch'),
  ('dwarfgeomancer', 'potion_mana'), ('dwarfgeomancer', 'torch'),
  ('forgedwarf', 'potion_strong_health'), ('forgedwarf', 'torch'),
  ('lavabehemoth', 'potion_strong_health'), ('lavabehemoth', 'scroll_xp'),
  ('abyssdemon', 'potion_strong_mana'), ('abyssdemon', 'scroll_xp'),
  ('elfraider', 'potion_health'), ('elfraider', 'rope'),
  ('frostelf', 'potion_health'), ('frostelf', 'potion_mana'),
  ('frostlancer', 'potion_strong_health'), ('frostlancer', 'scroll_xp'),
  ('giantant', 'potion_health'), ('giantant', 'rope');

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
    raise exception '045: nothing to drop for %', missing;
  end if;
end $$;
