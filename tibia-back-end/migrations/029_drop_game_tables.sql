-- 029: the last game_* tables leave. Their data has lived in the home_* tables
-- since 026 (gems, reset codes), 027 (stages, runs, records, danger levels) and
-- 028 (save), and the server no longer reads them. Before anything is dropped,
-- the copies are checked once more; if something is missing, nothing changes.
-- No "cascade": if another table still points to one of these, this stops.
set local lock_timeout = '10s';

do $$
begin
  if exists (select 1 from game_gem_ledger o where not exists (
       select 1 from home_gold_ledger n where n.currency = 'gems' and n.player_id = o.player_id and n.reason = o.reason
          and n.amount = o.amount and n.ref is not distinct from o.ref and n.created_at = o.created_at)) then
    raise exception '029: a gem change is missing from home_gold_ledger';
  end if;
  if exists (select 1 from game_stage o where not exists (select 1 from home_location n where n.game_key = o.id)) then
    raise exception '029: a stage is missing from home_location';
  end if;
  if exists (select 1 from game_stage_run o where not exists (
       select 1 from home_pvecombatlog n join home_location l on l.id = n.location_id
        where l.game_key = o.stage_id and n.player_id = o.player_id and n.date = o.finished_at and n.score = o.score)) then
    raise exception '029: a run is missing from home_pvecombatlog';
  end if;
  if exists (select 1 from home_stage_danger o where o.best_cleared > coalesce((
       select max(n.danger) from home_pvecombatlog n join home_location l on l.id = n.location_id
        where l.game_key = o.stage_id and n.player_id = o.player_id and n.status_combat = 'victory'), -1)) then
    raise exception '029: a danger level is missing from home_pvecombatlog';
  end if;
end $$;

drop table home_stage_danger;
drop table game_stage_open_run;
drop table game_stage_progress;
drop table game_stage_run;
drop table game_stage;
drop table game_gem_ledger;
drop table game_gem_wallet;
drop table game_password_reset;
drop table if exists game_player_state;

-- The first stage still had its old text, from before its boss.
update home_location set description = 'O salão do lich, cercado de fogo das almas. Chefe: Behemoth Abissal.'
 where game_key = 'lich_inferno' and description = 'Arena clássica com ondas variadas de monstros.';
