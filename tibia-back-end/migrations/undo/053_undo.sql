-- Undo 053: puts every monster back in the stages it left and takes the moved
-- ones out of the new ones.
-- Run by hand only, in one transaction (psql -1), and put the game from before
-- 053 back at the same time. Then:
--   delete from api_schema_migrations where name = '053_fewer_monsters_per_stage.sql';
update home_locationmonster lm
   set quantity = 1
  from (values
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
  ('lich_inferno', 'shadowdragon'), ('lich_inferno', 'mummy'), ('lich_inferno', 'wizard'), ('lich_inferno', 'orc'), ('lich_inferno', 'bat'), ('lich_inferno', 'demon'), ('lich_inferno', 'bloodmonster')
  ) as x (stage, monster)
  join home_location l on l.game_key = x.stage
  join home_monster m on m.game_key = x.monster
 where lm.location_id = l.id and lm.monster_id = m.id;

delete from home_locationmonster lm
 using (values
  ('caverna_de_cristal', 'icefiresprite'), ('caverna_de_cristal', 'icebushsniper')
  ) as x (stage, monster)
  join home_location l on l.game_key = x.stage
  join home_monster m on m.game_key = x.monster
 where lm.location_id = l.id and lm.monster_id = m.id;
