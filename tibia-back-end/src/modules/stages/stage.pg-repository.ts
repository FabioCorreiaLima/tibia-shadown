import type { Db } from "../../database/pool.js";
import { withTransaction } from "../../database/pool.js";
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
const PROGRESS_COLUMNS = "stage_id, runs, clears, best_time_seconds, best_score, total_kills, last_played_at";

export class PgStageRepository implements StageRepository {
  constructor(private readonly db: Db) {}

  async openRun(run: OpenStageRun, staleBefore: Date): Promise<void> {
    await withTransaction(this.db, async (client) => {
      await client.query(`delete from game_stage_open_run where player_id = $1 or started_at < $2`, [run.playerId, staleBefore]);
      await client.query(
        `insert into game_stage_open_run (id, player_id, stage_id, started_at, danger) values ($1, $2, $3, $4, $5)`,
        [run.id, run.playerId, run.stageId, run.startedAt, run.danger ?? 0],
      );
    });
  }

  async takeRun(id: string): Promise<OpenStageRun | null> {
    const { rows } = await this.db.query<OpenRunRow>(
      `delete from game_stage_open_run where id = $1 returning id, player_id, stage_id, started_at, danger`, [id],
    );
    return rows[0] ? toOpenRun(rows[0]) : null;
  }

  async findRun(id: string): Promise<OpenStageRun | null> {
    const { rows } = await this.db.query<OpenRunRow>(
      `select id, player_id, stage_id, started_at, danger from game_stage_open_run where id = $1`, [id],
    );
    return rows[0] ? toOpenRun(rows[0]) : null;
  }

  async list(): Promise<Stage[]> {
    const { rows } = await this.db.query<StageRow>(
      "select id, title, description, level_required, sort_order, available from game_stage order by sort_order, id",
    );
    return rows.map(toStage);
  }

  async findById(id: string): Promise<Stage | null> {
    const { rows } = await this.db.query<StageRow>(
      "select id, title, description, level_required, sort_order, available from game_stage where id = $1", [id],
    );
    return rows[0] ? toStage(rows[0]) : null;
  }

  async listProgress(playerId: number): Promise<StageProgress[]> {
    const { rows } = await this.db.query<ProgressRow>(
      `select ${PROGRESS_COLUMNS} from game_stage_progress where player_id = $1 order by stage_id`, [playerId],
    );
    return rows.map(toProgress);
  }

  async recordRun(playerId: number, stageId: string, r: StageRunResult): Promise<StageProgress> {
    return withTransaction(this.db, async (client) => {
      await client.query(
        `insert into game_stage_run (player_id, stage_id, cleared, time_seconds, score, kills, experience_gained, gold_gained)
         values ($1, $2, $3, $4, $5, $6, $7, $8)`,
        [playerId, stageId, r.cleared, r.timeSeconds, r.score, r.kills, r.experienceGained, r.goldGained],
      );
      const { rows } = await client.query<ProgressRow>(
        `insert into game_stage_progress as p
           (player_id, stage_id, runs, clears, best_time_seconds, best_score, total_kills, last_played_at)
         values ($1, $2, 1, $3::int, case when $4 then $5::int end, $6, $7, now())
         on conflict (player_id, stage_id) do update set
           runs = p.runs + 1,
           clears = p.clears + excluded.clears,
           best_time_seconds = case
             when excluded.best_time_seconds is null then p.best_time_seconds
             when p.best_time_seconds is null then excluded.best_time_seconds
             else least(p.best_time_seconds, excluded.best_time_seconds) end,
           best_score = greatest(p.best_score, excluded.best_score),
           total_kills = p.total_kills + excluded.total_kills,
           last_played_at = now()
         returning ${PROGRESS_COLUMNS}`,
        [playerId, stageId, r.cleared ? 1 : 0, r.cleared, r.timeSeconds, r.score, r.kills],
      );
      return toProgress(rows[0]!);
    });
  }

  async leaderboard(stageId: string, limit: number): Promise<LeaderboardEntry[]> {
    const { rows } = await this.db.query<{
      player_id: number; name: string; level: number; best_score: number; best_time_seconds: number | null;
    }>(
      `select g.player_id, p.name, p.level, g.best_score, g.best_time_seconds
         from game_stage_progress g join home_player p on p.id = g.player_id
        where g.stage_id = $1 order by g.best_score desc, g.best_time_seconds asc nulls last limit $2`,
      [stageId, limit],
    );
    return rows.map((r) => ({
      playerId: r.player_id, playerName: r.name, level: r.level, bestScore: r.best_score, bestTimeSeconds: r.best_time_seconds,
    }));
  }

  async listDanger(playerId: number): Promise<StageDanger[]> {
    const { rows } = await this.db.query<{ stage_id: string; best_cleared: number }>(
      `select stage_id, best_cleared from home_stage_danger where player_id = $1 order by stage_id`, [playerId],
    );
    return rows.map((r) => ({ stageId: r.stage_id, bestCleared: r.best_cleared }));
  }

  async recordDanger(playerId: number, stageId: string, level: number): Promise<void> {
    await this.db.query(
      `insert into home_stage_danger as d (player_id, stage_id, best_cleared) values ($1, $2, $3)
       on conflict (player_id, stage_id) do update
         set best_cleared = greatest(d.best_cleared, excluded.best_cleared), updated_at = now()`,
      [playerId, stageId, level],
    );
  }
}
