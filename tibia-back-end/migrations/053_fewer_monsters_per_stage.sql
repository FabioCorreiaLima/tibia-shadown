-- 053: at most six kinds of monsters in each stage, of one theme, as the players
-- asked. Who left a stage keeps its row in home_locationmonster with quantity 0,
-- which every query already reads as "does not live here"; nothing is deleted.
set local lock_timeout = '10s';

create temp table left_stage (stage text, monster text) on commit drop;
insert into left_stage values
  ('dark_forest', 'firesprite'),
  ('oasis_das_dunas', 'firesprite'),
  ('bosque_das_ruinas', 'skeleton'), ('bosque_das_ruinas', 'skeletonsoldier'), ('bosque_das_ruinas', 'orcwarrior'), ('bosque_das_ruinas', 'orcarcher'), ('bosque_das_ruinas', 'orcshaman'),
  ('bosque_dos_cogumelos', 'windsprite'), ('bosque_dos_cogumelos', 'elfraider'),
  ('ancient_ruins', 'darkslime'), ('ancient_ruins', 'earthfiresprite'),
  ('forgotten_crypt', 'darksprite'), ('forgotten_crypt', 'darkfiresprite'),
  ('poison_swamp', 'waterslime'),
  ('porto_naufragado', 'waterslimelarge'),
  ('templo_submerso', 'watersprite'),
  ('salao_das_estatuas', 'dwarfsoldier'), ('salao_das_estatuas', 'dwarfwarrior'), ('salao_das_estatuas', 'dwarfgeomancer'),
  ('mina_abandonada', 'skeletonelite'), ('mina_abandonada', 'earthsprite'), ('mina_abandonada', 'earthbushsniper'), ('mina_abandonada', 'darkfiresprite'),
  ('forja_vulcanica', 'earthslimelarge'), ('forja_vulcanica', 'skeletonelite'), ('forja_vulcanica', 'fireorcknight'), ('forja_vulcanica', 'fireorcshaman'),
  ('campo_de_cinzas', 'firesprite'), ('campo_de_cinzas', 'firebushmage'), ('campo_de_cinzas', 'earthfiresprite'), ('campo_de_cinzas', 'lavabehemoth'),
  ('ice_caverns', 'icesprite'), ('ice_caverns', 'icefiresprite'), ('ice_caverns', 'icebushsniper'), ('ice_caverns', 'iceboss'),
  ('caverna_de_cristal', 'electricsprite'), ('caverna_de_cristal', 'iceslimelarge'), ('caverna_de_cristal', 'frostbear'), ('caverna_de_cristal', 'frostshaman'), ('caverna_de_cristal', 'frostrider'),
  ('cidadela_celeste', 'lightsprite'), ('cidadela_celeste', 'icesprite'),
  ('catedral_profanada', 'darkslime'), ('catedral_profanada', 'darkslimelarge'),
  ('templo_em_ruinas', 'darksprite'), ('templo_em_ruinas', 'darkfiresprite'),
  ('terra_dos_mortos', 'bonedragon'), ('terra_dos_mortos', 'skeletonwarrior'), ('terra_dos_mortos', 'hornedskeleton'), ('terra_dos_mortos', 'skeletonarcher'), ('terra_dos_mortos', 'skeletonelite'), ('terra_dos_mortos', 'darksprite'),
  ('terra_amaldicoada', 'vampirenoble'), ('terra_amaldicoada', 'darkslimelarge'), ('terra_amaldicoada', 'darkfiresprite'), ('terra_amaldicoada', 'darkbushmage'),
  ('lich_inferno', 'shadowdragon'), ('lich_inferno', 'mummy'), ('lich_inferno', 'wizard'), ('lich_inferno', 'orc'), ('lich_inferno', 'bat'), ('lich_inferno', 'demon'), ('lich_inferno', 'bloodmonster');

update home_locationmonster lm
   set quantity = 0
  from left_stage x
  join home_location l on l.game_key = x.stage
  join home_monster m on m.game_key = x.monster
 where lm.location_id = l.id and lm.monster_id = m.id;

-- Moved to a stage of their own theme.
insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from (values
  ('caverna_de_cristal', 'icefiresprite'), ('caverna_de_cristal', 'icebushsniper')
  ) as x (stage, monster)
  join home_location l on l.game_key = x.stage
  join home_monster m on m.game_key = x.monster
 where not exists (select 1 from home_locationmonster y where y.location_id = l.id and y.monster_id = m.id);
