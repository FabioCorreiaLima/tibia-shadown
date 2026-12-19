import type pg from "pg";
import type { Db } from "../../database/pool.js";
import { inTransaction, type Transaction } from "../../database/unit-of-work.js";
import type { GemChange, GemReason, GemRepository } from "./gem.repository.js";

export class PgGemRepository implements GemRepository {
  constructor(private readonly db: Db) {}

  async balance(playerId: number): Promise<number> {
    const { rows } = await this.db.query<{ balance: number }>(
      "select balance from game_gem_wallet where player_id = $1", [playerId],
    );
    return rows[0]?.balance ?? 0;
  }

  grant(playerId: number, amount: number, reason: GemReason, ref: string | null, tx?: Transaction): Promise<GemChange> {
    return this.change(playerId, Math.abs(amount), reason, ref, tx);
  }

  spend(playerId: number, amount: number, reason: GemReason, ref: string | null, tx?: Transaction): Promise<GemChange> {
    return this.change(playerId, -Math.abs(amount), reason, ref, tx);
  }

  /** One locked read-check-write, so two requests at once can't both spend the same gems. */
  async has(playerId: number, reason: GemReason, ref: string): Promise<boolean> {
    const { rowCount } = await this.db.query(
      "select 1 from game_gem_ledger where player_id = $1 and reason = $2 and ref = $3 limit 1", [playerId, reason, ref]);
    return (rowCount ?? 0) > 0;
  }

  private change(playerId: number, amount: number, reason: GemReason, ref: string | null, tx?: Transaction): Promise<GemChange> {
    return inTransaction(this.db, tx, async (client: pg.PoolClient) => {
      await client.query(
        "insert into game_gem_wallet (player_id) values ($1) on conflict (player_id) do nothing", [playerId],
      );
      const { rows } = await client.query<{ balance: number }>(
        "select balance from game_gem_wallet where player_id = $1 for update", [playerId],
      );
      const balance = rows[0]?.balance ?? 0;
      if (ref !== null) {
        const seen = await client.query(
          "select 1 from game_gem_ledger where player_id = $1 and reason = $2 and ref = $3", [playerId, reason, ref],
        );
        if (seen.rowCount) return { done: false, repeated: true, balance };
      }
      const next = balance + amount;
      if (next < 0) return { done: false, repeated: false, balance };
      await client.query(
        "update game_gem_wallet set balance = $2, updated_at = now() where player_id = $1", [playerId, next],
      );
      await client.query(
        `insert into game_gem_ledger (player_id, amount, reason, ref, balance_after) values ($1, $2, $3, $4, $5)`,
        [playerId, amount, reason, ref, next],
      );
      return { done: true, repeated: false, balance: next };
    });
  }
}
