-- Undo 047: removes the orc camp, its boss and the boss's list. It stops if
-- someone has already played the stage, because the finished runs point to it;
-- hide it with status = false in that case. What the monsters got for the level of
-- the camp stays in their lists: the level of a stage keeps it from falling
-- where it should not.
-- Run by hand only, in one transaction (psql -1), and put the game from before
-- 047 back at the same time. Then:
--   delete from api_schema_migrations where name = '047_orc_camp.sql';
do $$
begin
  if exists (select 1 from home_pvecombatlog g join home_location l on l.id = g.location_id where l.game_key = 'acampamento_orc') then
    raise exception '047 undo: there are finished runs in the camp';
  end if;
end $$;
delete from home_activepvecombat where monster_id in (select id from home_monster where game_key = 'orc_chief');
delete from home_monsterloot where monster_id in (select id from home_monster where game_key = 'orc_chief');
delete from home_locationmonster where location_id in (select id from home_location where game_key = 'acampamento_orc');
delete from home_monster where game_key = 'orc_chief';
delete from home_location where game_key = 'acampamento_orc';
