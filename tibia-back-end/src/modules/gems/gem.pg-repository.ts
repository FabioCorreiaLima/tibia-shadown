import type pg from "pg";
import type { Db } from "../../database/pool.js";
import { inTransaction, type Transaction } from "../../database/unit-of-work.js";
import { ONCE_PER_ACCOUNT, type GemChange, type GemReason, type GemRepository } from "./gem.repository.js";

export class PgGemRepository implements GemRepository {
  constructor(private readonly db: Db) {}

  async balance(playerId: number): Promise<number> {
    const { rows } = await this.db.query<{ coins: number }>(
      "select a.coins from home_account a join home_player p on p.account_id = a.id where p.id = $1", [playerId],
    );
    return rows[0]?.coins ?? 0;
  }

  grant(playerId: number, amount: number, reason: GemReason, ref: string | null, tx?: Transaction): Promise<GemChange> {
    return this.change(playerId, Math.abs(amount), reason, ref, tx);
  }

  spend(playerId: number, amount: number, reason: GemReason, ref: string | null, tx?: Transaction): Promise<GemChange> {
    return this.change(playerId, -Math.abs(amount), reason, ref, tx);
  }

  async has(playerId: number, reason: GemReason, ref: string): Promise<boolean> {
    const { rowCount } = await this.db.query(
      "select 1 from home_gold_ledger where player_id = $1 and currency = 'gems' and reason = $2 and ref = $3 limit 1", [playerId, reason, ref]);
    return (rowCount ?? 0) > 0;
  }

  /** One locked read-check-write on the account's row, so two requests can't spend the same gems. */
  private change(playerId: number, amount: number, reason: GemReason, ref: string | null, tx?: Transaction): Promise<GemChange> {
    return inTransaction(this.db, tx, async (client: pg.PoolClient) => {
      const { rows } = await client.query<{ id: number; coins: number }>(
        `select a.id, a.coins from home_account a join home_player p on p.account_id = a.id
          where p.id = $1 for update of a`, [playerId],
      );
      const account = rows[0];
      if (!account) return { done: false, repeated: false, balance: 0 };
      const balance = account.coins;
      if (ref !== null) {
        const seen = await client.query(
          ONCE_PER_ACCOUNT.has(reason)
            ? `select 1 from home_gold_ledger l join home_player p on p.id = l.player_id
                where p.account_id = $1 and l.currency = 'gems' and l.reason = $2 and l.ref = $3`
            : "select 1 from home_gold_ledger where player_id = $1 and currency = 'gems' and reason = $2 and ref = $3",
          [ONCE_PER_ACCOUNT.has(reason) ? account.id : playerId, reason, ref],
        );
        if (seen.rowCount) return { done: false, repeated: true, balance };
      }
      const next = balance + amount;
      if (next < 0) return { done: false, repeated: false, balance };
      await client.query("update home_account set coins = $2 where id = $1", [account.id, next]);
      await client.query(
        `insert into home_gold_ledger (player_id, currency, amount, reason, ref, balance_after) values ($1, 'gems', $2, $3, $4, $5)`,
        [playerId, amount, reason, ref, next],
      );
      return { done: true, repeated: false, balance: next };
    });
  }
}
