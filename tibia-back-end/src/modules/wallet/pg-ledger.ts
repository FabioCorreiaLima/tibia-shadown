import type { Db } from "../../database/pool.js";
import type { Ledger, LedgerChange } from "./ledger.js";

/** Where a currency's balance is kept. */
export interface PgWallet<Reason extends string> {
  currency: "gold" | "gems" | "dust" | "bank";
  /** Reads the balance of character $1, as `holder` (the row's id) and `balance`; locks the row when asked. */
  select(lock: boolean): string;
  /** The table and column that hold it; the row is the `holder` that `select` names. */
  table: string;
  column: string;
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
    const { rowCount } = await this.db.query(this.given(reason), [playerId, this.wallet.currency, reason, ref]);
    return (rowCount ?? 0) > 0;
  }

  /** Finds the entry of character $1 (or of their account) in currency $2, for reason $3 and ref $4. */
  private given(reason: Reason) {
    const who = this.wallet.oncePerAccount?.has(reason)
      ? "l.player_id in (select o.id from home_player p join home_player o on o.account_id = p.account_id where p.id = $1)"
      : "l.player_id = $1";
    return `select 1 from home_gold_ledger l where ${who} and l.currency = $2 and l.reason = $3 and l.ref = $4 limit 1`;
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
      await this.db.lockPlayer(playerId);
      const { rows } = await client.query<{ holder: number; balance: number }>(this.wallet.select(true), [playerId]);
      const row = rows[0];
      if (!row) return { done: false, repeated: false, balance: 0 };
      const next = row.balance + amount;
      if (next < 0) return { done: false, repeated: ref !== null && await this.has(playerId, reason, ref), balance: row.balance };
      // Checks, pays and writes it down in one trip. Only after the lock above, so it sees what the change before it saved.
      const { rowCount } = await client.query(
        `with given as (${this.given(reason)}),
              paid as (update ${this.wallet.table} set ${this.wallet.column} = $7::bigint
                        where id = $5::bigint and not exists (select 1 from given) returning id)
         insert into home_gold_ledger (player_id, currency, reason, ref, amount, balance_after)
         select $1, $2, $3, $4, $6::bigint, $7::bigint from paid`,
        [playerId, this.wallet.currency, reason, ref, row.holder, amount, next],
      );
      return rowCount ? { done: true, repeated: false, balance: next } : { done: false, repeated: true, balance: row.balance };
    });
  }
}
