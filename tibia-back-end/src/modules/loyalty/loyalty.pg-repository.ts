import type { Db } from "../../database/pool.js";
import type { LoyaltyRepository } from "./loyalty.repository.js";

export class PgLoyaltyRepository implements LoyaltyRepository {
  constructor(private readonly db: Db) {}

  async markDay(accountId: number, day: string) {
    await this.db.query(
      "insert into home_loyalty_day (account_id, day) values ($1, $2::date) on conflict do nothing", [accountId, day]);
  }

  async countDays(accountId: number) {
    const { rows } = await this.db.query<{ n: string }>(
      "select count(*) as n from home_loyalty_day where account_id = $1", [accountId]);
    return Number(rows[0]?.n ?? 0);
  }

  async hasDay(accountId: number, day: string) {
    const { rowCount } = await this.db.query(
      "select 1 from home_loyalty_day where account_id = $1 and day = $2::date", [accountId, day]);
    return (rowCount ?? 0) > 0;
  }
}
