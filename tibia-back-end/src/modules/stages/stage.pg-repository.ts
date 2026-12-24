import type { Db } from "../../database/pool.js";
import { RUN_TTL_MS } from "./stage-run.js";
import type { LeaderboardEntry, OpenStageRun, Stage, StageDanger, StageProgress, StageRepository, StageRunResult } from "./stage.repository.js";

interface StageRow {
  id: string; title: string; description: string; level_required: number; sort_order: number; available: boolean;
}
interface ProgressRow {
  stage_id: string; runs: number; clears: number; best_time_seconds: number | null;
  best_score: number; total_kills: number; last_played_at: Date;
}

const toStage = (r: StageRow): Stage => ({
  id: r.id, title: r.title, description: r.description, levelRequired: r.level_required,
  sortOrder: r.sort_order, available: r.available,
});
const toProgress = (r: ProgressRow): StageProgress => ({
  stageId: r.stage_id, runs: r.runs, clears: r.clears, bestTimeSeconds: r.best_time_seconds,
  bestScore: r.best_score, totalKills: r.total_kills, lastPlayedAt: r.last_played_at,
});
interface OpenRunRow { id: string; player_id: string | number; stage_id: string; started_at: Date; danger: number | null }
const toOpenRun = (r: OpenRunRow): OpenStageRun => ({
  id: r.id, playerId: Number(r.player_id), stageId: r.stage_id, startedAt: r.started_at, danger: r.danger ?? 0,
});
/** The stages are the places (home_location) that have a game_key. */
const SELECT_STAGE = `select game_key as id, name as title, description, level_requirement as level_required, pos as sort_order,
         status as available from home_location where game_key is not null`;
/** Records are worked out from the finished runs, so they can never disagree with them. */
const SELECT_PROGRESS = `select l.game_key as stage_id, count(*) as runs,
         count(*) filter (where g.status_combat = 'victory') as clears,
         min(g.time_combat) filter (where g.status_combat = 'victory') as best_time_seconds,
         max(g.score) as best_score, sum(g.monsters_killed)::bigint as total_kills, max(g.date) as last_played_at
    from home_pvecombatlog g join home_location l on l.id = g.location_id`;
const OPEN_RUN_COLUMNS = "c.run_id as id, c.player_id, l.game_key as stage_id, c.start_time as started_at, c.danger";
const SELECT_OPEN_RUN = `select ${OPEN_RUN_COLUMNS}
    from home_activepvecombat c
    join home_locationmonster lm on lm.id = c.location_monster_id
    join home_location l on l.id = lm.location_id
   where c.run_id = $1`;

export class PgStageRepository implements StageRepository {
  constructor(private readonly db: Db) {}

  async openRun(run: OpenStageRun, staleBefore: Date): Promise<void> {
    await this.db.transaction(async (client) => {
      await client.query(
        `delete from home_activepvecombat where run_id is not null and (player_id = $1 or start_time < $2)`, [run.playerId, staleBefore]);
      const { rowCount } = await client.query(
        `insert into home_activepvecombat
           (run_id, player_id, danger, start_time, end_time, actual_end_time, time_combat, monster_id, location_monster_id)
         select $1, $2, $3, $4, $5, $5, $6, lm.monster_id, lm.id
           from home_location l
           join home_locationmonster lm on lm.location_id = l.id
           join home_monster m on m.id = lm.monster_id and m.race = 'boss'
          where l.game_key = $7 order by lm.id limit 1`,
        [run.id, run.playerId, run.danger, run.startedAt, new Date(run.startedAt.getTime() + RUN_TTL_MS),
          RUN_TTL_MS / 1000, run.stageId],
      );
      if (!rowCount) throw new Error(`Stage ${run.stageId} has no boss in home_locationmonster`);
    });
  }

  async takeRun(id: string): Promise<OpenStageRun | null> {
    const { rows } = await this.db.query<OpenRunRow>(
      `delete from home_activepvecombat c using home_locationmonster lm, home_location l
        where c.run_id = $1 and lm.id = c.location_monster_id and l.id = lm.location_id
        returning ${OPEN_RUN_COLUMNS}`, [id]);
    return rows[0] ? toOpenRun(rows[0]) : null;
  }

  async dropRuns(playerId: number): Promise<void> {
    await this.db.query("delete from home_activepvecombat where run_id is not null and player_id = $1", [playerId]);
  }

  async findRun(id: string): Promise<OpenStageRun | null> {
    const { rows } = await this.db.query<OpenRunRow>(SELECT_OPEN_RUN, [id]);
    return rows[0] ? toOpenRun(rows[0]) : null;
  }

  async list(): Promise<Stage[]> {
    const { rows } = await this.db.query<StageRow>(`${SELECT_STAGE} order by pos, game_key`);
    return rows.map(toStage);
  }

  async listProgress(playerId: number): Promise<StageProgress[]> {
    const { rows } = await this.db.query<ProgressRow>(
      `${SELECT_PROGRESS} where g.player_id = $1 group by l.game_key order by l.game_key`, [playerId],
    );
    return rows.map(toProgress);
  }

  async recordRun(playerId: number, stageId: string, r: StageRunResult, danger: number): Promise<StageProgress> {
    return this.db.transaction(async (client) => {
      // One run of a character at a time, so only one can be its first clear.
      await this.db.lockPlayer(playerId);
      // The columns of the site's turn-based combat stay 0 or empty.
      await client.query(
        `insert into home_pvecombatlog (
           date, player_id, location_id, monster, status_combat, time_combat, score, monsters_killed,
           experience_gained, gold_gained, danger, level, vocation, initial_player_health, player_health_lost,
           average_damage_player_caused, average_damage_monster_caused, loot_received, loot_not_received,
           health_recovered, mana_spent_on_healing, total_turns, initial_player_healthmax,
           total_damage_to_monsters, total_damage_to_player, healing_spells_used)
         select now(), p.id, l.id, l.name, $3, $4, $5, $6, $7, $8, $9, p.level, v.name,
                0, 0, 0, 0, '[]', '[]', 0, 0, 0, 0, 0, 0, '[]'
           from home_player p
           join home_location l on l.game_key = $2
           left join home_vocation v on v.id = p.vocation_id
          where p.id = $1`,
        [playerId, stageId, r.cleared ? "victory" : "defeat", r.timeSeconds, r.score, r.kills, r.experienceGained, r.goldGained, danger],
      );
      const { rows } = await client.query<ProgressRow>(
        `${SELECT_PROGRESS} where g.player_id = $1 and l.game_key = $2 group by l.game_key`, [playerId, stageId],
      );
      return toProgress(rows[0]!);
    });
  }

  async leaderboard(stageId: string, limit: number): Promise<LeaderboardEntry[]> {
    const { rows } = await this.db.query<{
      player_id: number; name: string; level: number; best_score: number; best_time_seconds: number | null;
    }>(
      `select p.id as player_id, p.name, p.level, best.best_score, best.best_time_seconds
         from (select g.player_id, max(g.score) as best_score,
                      min(g.time_combat) filter (where g.status_combat = 'victory') as best_time_seconds
                 from home_pvecombatlog g join home_location l on l.id = g.location_id
                where l.game_key = $1 group by g.player_id
                order by best_score desc, best_time_seconds asc nulls last, g.player_id limit $2) best
         join home_player p on p.id = best.player_id
        order by best.best_score desc, best.best_time_seconds asc nulls last, p.id`,
      [stageId, limit],
    );
    return rows.map((r) => ({
      playerId: r.player_id, playerName: r.name, level: r.level, bestScore: r.best_score, bestTimeSeconds: r.best_time_seconds,
    }));
  }

  async listDanger(playerId: number): Promise<StageDanger[]> {
    const { rows } = await this.db.query<{ stage_id: string; best_cleared: number }>(
      `select l.game_key as stage_id, max(g.danger) as best_cleared
         from home_pvecombatlog g join home_location l on l.id = g.location_id
        where g.player_id = $1 and g.status_combat = 'victory' and g.danger is not null
        group by l.game_key order by l.game_key`, [playerId],
    );
    return rows.map((r) => ({ stageId: r.stage_id, bestCleared: r.best_cleared }));
  }
}
