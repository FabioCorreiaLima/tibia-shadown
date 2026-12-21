-- Undo 027: takes the runs (with those finished since) back to game_stage_run,
-- works the records and danger levels out again, and removes the stages and
-- monsters from the home_* tables. Runs under way are lost.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 027 back at the same time. Then:
--   delete from api_schema_migrations where name = '027_stages_in_home_tables.sql';
delete from game_stage_run;
insert into game_stage_run (player_id, stage_id, cleared, time_seconds, score, kills, experience_gained, gold_gained, finished_at)
select g.player_id, l.game_key, g.status_combat = 'victory', g.time_combat, g.score, g.monsters_killed,
       g.experience_gained, g.gold_gained, g.date
  from home_pvecombatlog g join home_location l on l.id = g.location_id order by g.id;

delete from game_stage_progress;
insert into game_stage_progress (player_id, stage_id, runs, clears, best_time_seconds, best_score, total_kills, last_played_at)
select player_id, stage_id, count(*), count(*) filter (where cleared), min(time_seconds) filter (where cleared),
       max(score), sum(kills), max(finished_at)
  from game_stage_run group by player_id, stage_id;

insert into home_stage_danger as d (player_id, stage_id, best_cleared)
select g.player_id, l.game_key, max(g.danger)
  from home_pvecombatlog g join home_location l on l.id = g.location_id
 where g.status_combat = 'victory' and g.danger is not null group by g.player_id, l.game_key
on conflict (player_id, stage_id) do update set best_cleared = excluded.best_cleared, updated_at = now();

delete from home_activepvecombat where run_id is not null;
delete from home_pvecombatlog where location_id is not null;
delete from home_locationmonster where location_id in (select id from home_location where game_key is not null);
delete from home_location where game_key is not null;
delete from home_monster where game_key is not null;
delete from home_city c where c.name = 'Shadown' and not exists (select 1 from home_location l where l.city_id = c.id)
  and not exists (select 1 from home_player p where p.town_id = c.id);

drop index if exists home_activepvecombat_run_idx;
alter table home_activepvecombat drop column if exists run_id, drop column if exists danger;
drop index if exists home_pvecombatlog_player_location_idx;
drop index if exists home_pvecombatlog_location_idx;
alter table home_pvecombatlog drop column if exists location_id, drop column if exists danger, drop column if exists score,
  drop column if exists experience_gained, drop column if exists gold_gained;
drop index if exists home_monster_game_key_idx;
alter table home_monster drop column if exists game_key;
drop index if exists home_location_game_key_idx;
alter table home_location drop column if exists game_key, drop column if exists status;
