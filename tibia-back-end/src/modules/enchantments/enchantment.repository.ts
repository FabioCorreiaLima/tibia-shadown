/** A character's active enchantments (home_enchantment), each with when it ends. */
export interface EnchantmentRepository {
  list(playerId: number): Promise<Array<{ kind: string; expiresAt: Date }>>;
  /** Sets the enchantment to end at `expiresAt`, replacing an older one of the same kind. */
  set(playerId: number, kind: string, expiresAt: Date): Promise<void>;
}
