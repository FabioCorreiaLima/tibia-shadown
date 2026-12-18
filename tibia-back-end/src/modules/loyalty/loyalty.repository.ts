/** The game days on which each account played (home_loyalty_day). */
export interface LoyaltyRepository {
  /** Saves the day (YYYY-MM-DD); playing twice on the same day counts once. */
  markDay(accountId: number, day: string): Promise<void>;
  countDays(accountId: number): Promise<number>;
  hasDay(accountId: number, day: string): Promise<boolean>;
}
