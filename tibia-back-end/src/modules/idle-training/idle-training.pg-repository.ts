import type { Db } from "../../database/pool.js";
import type { IdleTrainingRepository, OfflineSession } from "./idle-training.repository.js";

interface Row {
  started_at: Date;
  stage_key: string | null;
}

const toSession = (row: Row | undefined): OfflineSession | null =>
  row ? { startedAt: row.started_at, stageId: row.stage_key } : null;

export class PgIdleTrainingRepository implements IdleTrainingRepository {
  constructor(private readonly db: Db) {}

  async find(playerId: number) {
    const { rows } = await this.db.query<Row>(
      "select started_at, stage_key from home_idle_training where player_id = $1", [playerId]);
    return toSession(rows[0]);
  }

  async start(playerId: number, { startedAt, stageId }: OfflineSession) {
    const { rowCount } = await this.db.query(
      "insert into home_idle_training (player_id, started_at, stage_key) values ($1, $2, $3) on conflict (player_id) do nothing",
      [playerId, startedAt, stageId]);
    return (rowCount ?? 0) > 0;
  }

  async finish(playerId: number) {
    // Deleting and reading in one statement, so a session is paid only once.
    const { rows } = await this.db.query<Row>(
      "delete from home_idle_training where player_id = $1 returning started_at, stage_key", [playerId]);
    return toSession(rows[0]);
  }
}
