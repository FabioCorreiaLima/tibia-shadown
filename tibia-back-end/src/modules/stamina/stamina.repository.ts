/** The points a character had at a moment; what came back since then is worked out from the clock. */
export interface StoredStamina {
  points: number;
  updatedAt: Date;
}

/** Stamina of each character (home_player.stamina_amount and stamina_updated_at). */
export interface StaminaRepository {
  find(playerId: number): Promise<StoredStamina | null>;
  save(playerId: number, stamina: StoredStamina): Promise<void>;
}
