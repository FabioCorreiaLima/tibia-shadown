import type pg from "pg";
import type { Db } from "../../database/pool.js";
import { inTransaction, type Transaction } from "../../database/unit-of-work.js";
import type { GoldChange, GoldReason, GoldRepository } from "./gold.repository.js";

export class PgGoldRepository implements GoldRepository {
  constructor(private readonly db: Db) {}

  async balance(playerId: number): Promise<number> {
    const { rows } = await this.db.query<{ balance: string | number }>(
      "select balance from home_player where id = $1", [playerId],
    );
    return Number(rows[0]?.balance ?? 0);
  }

  grant(playerId: number, amount: number, reason: GoldReason, ref: string | null, tx?: Transaction): Promise<GoldChange> {
    return this.change(playerId, Math.abs(amount), reason, ref, tx);
  }

  spend(playerId: number, amount: number, reason: GoldReason, ref: string | null, tx?: Transaction): Promise<GoldChange> {
    return this.change(playerId, -Math.abs(amount), reason, ref, tx);
  }

  async has(playerId: number, reason: GoldReason, ref: string): Promise<boolean> {
    const { rowCount } = await this.db.query(
      "select 1 from home_gold_ledger where player_id = $1 and currency = 'gold' and reason = $2 and ref = $3 limit 1", [playerId, reason, ref]);
    return (rowCount ?? 0) > 0;
  }

  async earnedSince(playerId: number, reason: GoldReason, since: Date): Promise<number> {
    const { rows } = await this.db.query<{ total: string | number }>(
      `select coalesce(sum(amount), 0) as total from home_gold_ledger
        where player_id = $1 and currency = 'gold' and reason = $2 and created_at >= $3 and amount > 0`,
      [playerId, reason, since],
    );
    return Number(rows[0]?.total ?? 0);
  }

  /** One locked read-check-write on the character's row, so two requests can't spend the same gold. */
  private change(playerId: number, amount: number, reason: GoldReason, ref: string | null, tx?: Transaction): Promise<GoldChange> {
    return inTransaction(this.db, tx, async (client: pg.PoolClient) => {
      const { rows } = await client.query<{ balance: string | number }>(
        "select balance from home_player where id = $1 for update", [playerId],
      );
      const balance = Number(rows[0]?.balance ?? 0);
      if (!rows[0]) return { done: false, repeated: false, balance };
      if (ref !== null) {
        const seen = await client.query(
          "select 1 from home_gold_ledger where player_id = $1 and currency = 'gold' and reason = $2 and ref = $3", [playerId, reason, ref],
        );
        if (seen.rowCount) return { done: false, repeated: true, balance };
      }
      const next = balance + amount;
      if (next < 0) return { done: false, repeated: false, balance };
      await client.query("update home_player set balance = $2 where id = $1", [playerId, next]);
      await client.query(
        "insert into home_gold_ledger (player_id, currency, amount, reason, ref, balance_after) values ($1, 'gold', $2, $3, $4, $5)",
        [playerId, amount, reason, ref, next],
      );
      return { done: true, repeated: false, balance: next };
    });
  }
}
