import type { Db } from "../../database/pool.js";
import type { IdleTrainingRepository } from "./idle-training.repository.js";

export class PgIdleTrainingRepository implements IdleTrainingRepository {
  constructor(private readonly db: Db) {}

  async find(playerId: number) {
    const { rows } = await this.db.query<{ started_at: Date }>(
      "select started_at from home_idle_training where player_id = $1", [playerId]);
    return rows[0]?.started_at ?? null;
  }

  async start(playerId: number, startedAt: Date) {
    const { rowCount } = await this.db.query(
      "insert into home_idle_training (player_id, started_at) values ($1, $2) on conflict (player_id) do nothing",
      [playerId, startedAt]);
    return (rowCount ?? 0) > 0;
  }

  async finish(playerId: number) {
    // Deleting and reading in one statement, so a session is paid only once.
    const { rows } = await this.db.query<{ started_at: Date }>(
      "delete from home_idle_training where player_id = $1 returning started_at", [playerId]);
    return rows[0]?.started_at ?? null;
  }
}
