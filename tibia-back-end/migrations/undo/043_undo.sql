-- Undo 043: removes the nine monsters, where they live and their lists.
-- Run by hand only, in one transaction (psql -1), and put the game from before
-- 043 back at the same time. Then:
--   delete from api_schema_migrations where name = '043_new_monsters.sql';
create temp table gone on commit drop as
  select id from home_monster where game_key in ('shadowwolf', 'skeletonwarrior', 'hornedskeleton', 'skeletonarcher',
                     'reapermage', 'lich', 'shadowmantis', 'bonedragon', 'shadowdragon');
delete from home_activepvecombat where monster_id in (select id from gone);
delete from home_monsterloot where monster_id in (select id from gone);
delete from home_locationmonster where monster_id in (select id from gone);
delete from home_monster where id in (select id from gone);
