import type { Db } from "../../database/pool.js";
import type { Ledger, LedgerChange } from "./ledger.js";

/** Where a currency's balance is kept. */
export interface PgWallet<Reason extends string> {
  currency: "gold" | "gems" | "dust" | "bank";
  /** Reads the balance of character $1, as `holder` (the row's id) and `balance`; locks the row when asked. */
  select(lock: boolean): string;
  /** Sets the balance of the row $1 to $2. */
  update: string;
  /** Reasons given once to the whole account, whichever character asks first. */
  oncePerAccount?: ReadonlySet<Reason>;
}

export class PgLedger<Reason extends string> implements Ledger<Reason> {
  constructor(protected readonly db: Db, private readonly wallet: PgWallet<Reason>) {}

  async balance(playerId: number): Promise<number> {
    const { rows } = await this.db.query<{ balance: number }>(this.wallet.select(false), [playerId]);
    return rows[0]?.balance ?? 0;
  }

  grant(playerId: number, amount: number, reason: Reason, ref: string | null) {
    return this.change(playerId, Math.abs(amount), reason, ref);
  }

  spend(playerId: number, amount: number, reason: Reason, ref: string | null) {
    return this.change(playerId, -Math.abs(amount), reason, ref);
  }

  async has(playerId: number, reason: Reason, ref: string): Promise<boolean> {
    const who = this.wallet.oncePerAccount?.has(reason)
      ? "l.player_id in (select o.id from home_player p join home_player o on o.account_id = p.account_id where p.id = $1)"
      : "l.player_id = $1";
    const { rowCount } = await this.db.query(
      `select 1 from home_gold_ledger l where ${who} and l.currency = $2 and l.reason = $3 and l.ref = $4 limit 1`,
      [playerId, this.wallet.currency, reason, ref]);
    return (rowCount ?? 0) > 0;
  }

  async count(playerId: number, reason: Reason, refPrefix: string): Promise<number> {
    const { rows } = await this.db.query<{ count: number }>(
      `select count(*)::int as count from home_gold_ledger
        where player_id = $1 and currency = $2 and reason = $3 and starts_with(ref, $4)`,
      [playerId, this.wallet.currency, reason, refPrefix]);
    return rows[0]!.count;
  }

  /** One locked read-check-write on the row that holds the balance, so two requests can't spend the same money. */
  private change(playerId: number, amount: number, reason: Reason, ref: string | null): Promise<LedgerChange> {
    return this.db.transaction(async (client) => {
      // The character first, then the account or the bag: the order every change follows, so none waits in a circle.
      await client.query("select 1 from home_player where id = $1 for no key update", [playerId]);
      const { rows } = await client.query<{ holder: number; balance: number }>(this.wallet.select(true), [playerId]);
      const row = rows[0];
      if (!row) return { done: false, repeated: false, balance: 0 };
      if (ref !== null && await this.has(playerId, reason, ref)) return { done: false, repeated: true, balance: row.balance };
      const next = row.balance + amount;
      if (next < 0) return { done: false, repeated: false, balance: row.balance };
      await client.query(this.wallet.update, [row.holder, next]);
      await client.query(
        "insert into home_gold_ledger (player_id, currency, amount, reason, ref, balance_after) values ($1, $2, $3, $4, $5, $6)",
        [playerId, this.wallet.currency, amount, reason, ref, next],
      );
      return { done: true, repeated: false, balance: next };
    });
  }
}
