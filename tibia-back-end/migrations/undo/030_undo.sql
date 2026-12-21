-- Undo 030: removes the lists of the game's monsters and the six monsters it
-- added. Lists of the site's own monsters (no game_key) stay.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 030 back at the same time. Then:
--   delete from api_schema_migrations where name = '030_monster_loot.sql';
delete from home_monsterloot l using home_monster m where m.id = l.monster_id and m.game_key is not null;
delete from home_locationmonster lm using home_monster m
 where m.id = lm.monster_id and m.game_key in ('mummy', 'wizard', 'orc', 'bat', 'demon', 'bloodmonster');
delete from home_monster where game_key in ('mummy', 'wizard', 'orc', 'bat', 'demon', 'bloodmonster');
update home_locationmonster lm set quantity = 1 from home_location l
 where l.id = lm.location_id and l.game_key = 'lich_inferno' and lm.quantity = 0;
