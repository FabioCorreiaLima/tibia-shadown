import type { Db } from "../../database/pool.js";
import { PgLedger } from "../wallet/pg-ledger.js";
import type { BankReason, BankRepository } from "./bank.repository.js";

export class PgBankRepository extends PgLedger<BankReason> implements BankRepository {
  constructor(db: Db) {
    super(db, {
      currency: "bank",
      select: (lock) => `select id as holder, coalesce(bank_gold, 0) as balance from home_player where id = $1${lock ? " for no key update" : ""}`,
      update: "update home_player set bank_gold = $2 where id = $1",
    });
  }

  async interestDay(playerId: number) {
    const { rows } = await this.db.query<{ day: string | null }>(
      "select to_char(bank_interest_day, 'YYYY-MM-DD') as day from home_player where id = $1", [playerId]);
    return rows[0]?.day ?? null;
  }

  async setInterestDay(playerId: number, day: string) {
    await this.db.query("update home_player set bank_interest_day = $2::date where id = $1", [playerId, day]);
  }
}
