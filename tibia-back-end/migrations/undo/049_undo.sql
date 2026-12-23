-- Undo 049: removes the sunken temple, its boss, its five monsters and their
-- lists. It stops if someone has already played the stage, because the finished
-- runs point to it; hide it with status = false in that case. What the other two
-- monsters got for the level of the temple stays in their lists: the level of a
-- stage keeps it from falling where it should not.
-- Run by hand only, in one transaction (psql -1), and put the game from before
-- 049 back at the same time. Then:
--   delete from api_schema_migrations where name = '049_sunken_temple.sql';
do $$
begin
  if exists (select 1 from home_pvecombatlog g join home_location l on l.id = g.location_id where l.game_key = 'templo_submerso') then
    raise exception '049 undo: there are finished runs in the temple';
  end if;
end $$;
delete from home_activepvecombat where monster_id in (select id from home_monster where game_key in ('drowned_king', 'fishman', 'coralcrab', 'tidepriestess', 'hammerhead', 'abyssshark'));
delete from home_monsterloot where monster_id in (select id from home_monster where game_key in ('drowned_king', 'fishman', 'coralcrab', 'tidepriestess', 'hammerhead', 'abyssshark'));
delete from home_locationmonster where location_id in (select id from home_location where game_key = 'templo_submerso');
delete from home_monster where game_key in ('drowned_king', 'fishman', 'coralcrab', 'tidepriestess', 'hammerhead', 'abyssshark');
delete from home_location where game_key = 'templo_submerso';
