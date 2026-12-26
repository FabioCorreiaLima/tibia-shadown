/** The points a character had at a moment; what came back since then is worked out from the clock. */
export interface StoredStamina {
  points: number;
  updatedAt: Date;
  /** The game day (YYYY-MM-DD) of the last stamina potion; null when there was none. */
  potionDay: string | null;
}

/** Stamina of each character (home_player) and the day of its last potion (home_playerpotionusage). */
export interface StaminaRepository {
  find(playerId: number): Promise<StoredStamina | null>;
  /** Keeps the points; the potion's day only changes in drankPotion(). */
  save(playerId: number, stamina: StoredStamina): Promise<void>;
  /** Counts a potion (item key) drunk on this game day. The character's row is locked. */
  drankPotion(playerId: number, item: string, day: string): Promise<void>;
}
