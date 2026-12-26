import type { Db } from "../../database/pool.js";
import type { VipRepository } from "./vip.repository.js";

export class PgVipRepository implements VipRepository {
  constructor(private readonly db: Db) {}

  async untilOf(playerId: number) {
    const { rows } = await this.db.query<{ vip_time: Date | null }>(
      "select a.vip_time from home_account a join home_player p on p.account_id = a.id where p.id = $1", [playerId]);
    return rows[0]?.vip_time ?? null;
  }

  async extend(playerId: number, days: number, now: Date) {
    const { rows } = await this.db.query<{ vip_time: Date }>(
      `update home_account a set vip_time = greatest(a.vip_time, $3::timestamptz) + make_interval(hours => 24 * $2)
         from home_player p where p.account_id = a.id and p.id = $1 returning a.vip_time`, [playerId, days, now]);
    return rows[0]!.vip_time;
  }
}
