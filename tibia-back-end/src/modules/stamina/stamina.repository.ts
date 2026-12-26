/** The points a character had at a moment; what came back since then is worked out from the clock. */
export interface StoredStamina {
  points: number;
  updatedAt: Date;
  /** The game day (YYYY-MM-DD) of the last stamina potion; null when there was none. */
  potionDay: string | null;
}

/** Stamina of each character (home_player.stamina_amount, stamina_updated_at and stamina_potion_day). */
export interface StaminaRepository {
  find(playerId: number): Promise<StoredStamina | null>;
  save(playerId: number, stamina: StoredStamina): Promise<void>;
}
