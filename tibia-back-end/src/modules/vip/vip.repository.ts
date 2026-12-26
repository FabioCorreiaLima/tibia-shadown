/** Until when each account is VIP (home_account.vip_time, which the site already had). */
export interface VipRepository {
  /** Null when the account never was. */
  untilOf(playerId: number): Promise<Date | null>;
  /** Adds days to what is left, or from `now` when nothing is; returns the new end. */
  extend(playerId: number, days: number, now: Date): Promise<Date>;
}
