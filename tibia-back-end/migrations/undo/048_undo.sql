-- Undo 048: removes its six monsters, where they live and their lists, and gives
-- the three bosses their former names. Run by hand only, in one transaction
-- (psql -1), and put the game from before 048 back at the same time. Then:
--   delete from api_schema_migrations where name = '048_new_monsters_and_boss_names.sql';
update home_monster m set name = v.name, description = v.description
  from (values
  ('ash_phoenix', 'Titã de Fogo e Gelo', 'Fênix de Cinzas', 'Uma ave feita das cinzas do campo queimado. Cada vez que parece cair, o fogo dentro dela volta a acender e cura as feridas.'),
  ('spore_queen', 'Ancião do Bosque', 'Rainha dos Esporos', 'Governa o bosque escuro onde os cogumelos brilham. Solta nuvens de esporos que envenenam e faz o próprio chapéu crescer de novo.'),
  ('storm_griffin', 'Senhor da Tempestade', 'Grifo da Tempestade', 'Metade águia, metade leão, faz ninho no alto da cidadela entre as nuvens. Os raios não o ferem, e cada bater de asas traz uma rajada de vento.')
  ) as v(game_key, before, name, description)
 where m.game_key = v.game_key and m.name = v.before;
update home_location l set description = replace(l.description, v.before, v.name)
  from (values
  ('campo_de_cinzas', 'Titã de Fogo e Gelo', 'Fênix de Cinzas'),
  ('bosque_dos_cogumelos', 'Ancião do Bosque', 'Rainha dos Esporos'),
  ('cidadela_celeste', 'Senhor da Tempestade', 'Grifo da Tempestade')
  ) as v(game_key, before, name)
 where l.game_key = v.game_key;

create temp table gone on commit drop as
  select id from home_monster where game_key in ('bubbleslime', 'bloodslime', 'knightslime', 'stonegolem', 'jackal', 'shadowjackal');
delete from home_activepvecombat where monster_id in (select id from gone);
delete from home_monsterloot where monster_id in (select id from gone);
delete from home_locationmonster where monster_id in (select id from gone);
delete from home_monster where id in (select id from gone);
