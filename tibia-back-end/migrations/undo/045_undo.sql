-- Undo 045: removes the polar bears and the orcs, where they live and their lists.
-- Run by hand only, in one transaction (psql -1), and put the game from before
-- 045 back at the same time. Then:
--   delete from api_schema_migrations where name = '045_bears_and_orcs.sql';
create temp table gone on commit drop as
  select id from home_monster where game_key in ('frostbear', 'frostshaman', 'frostrider',
                     'orcwarrior', 'orcarcher', 'orcshaman', 'fireorcknight', 'fireorcshaman');
delete from home_activepvecombat where monster_id in (select id from gone);
delete from home_monsterloot where monster_id in (select id from gone);
delete from home_locationmonster where monster_id in (select id from gone);
delete from home_monster where id in (select id from gone);
