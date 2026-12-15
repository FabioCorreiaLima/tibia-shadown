import type { Queryable } from "../../database/pool.js";
import type { GameState, GameStateRepository } from "./game-state.repository.js";

export class PgGameStateRepository implements GameStateRepository {
  constructor(private readonly db: Queryable) {}

  async find(playerId: number): Promise<GameState | null> {
    const { rows } = await this.db.query<{ player_id: number; state: Record<string, unknown>; updated_at: Date }>(
      `select player_id, state, updated_at from game_player_state where player_id = $1`,
      [playerId],
    );
    const row = rows[0];
    return row ? { playerId: row.player_id, state: row.state, updatedAt: row.updated_at } : null;
  }

  async save(playerId: number, state: Record<string, unknown>): Promise<GameState> {
    // Update first and insert only if nothing was there, so this works whether
    // or not the table has a unique constraint on player_id.
    const json = JSON.stringify(state);
    const updated = await this.db.query<{ updated_at: Date }>(
      `update game_player_state set state = $2::jsonb, updated_at = now() where player_id = $1 returning updated_at`,
      [playerId, json],
    );
    if (updated.rows[0]) return { playerId, state, updatedAt: updated.rows[0].updated_at };
    const inserted = await this.db.query<{ updated_at: Date }>(
      `insert into game_player_state (player_id, state, updated_at) values ($1, $2::jsonb, now()) returning updated_at`,
      [playerId, json],
    );
    return { playerId, state, updatedAt: inserted.rows[0]!.updated_at };
  }
}
