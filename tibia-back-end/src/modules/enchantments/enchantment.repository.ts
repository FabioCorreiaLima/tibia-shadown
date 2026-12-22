
/** A character's enchantments (home_enchantment): when each ends and the item it is on. */
export interface EnchantmentRepository {
  list(playerId: number): Promise<Array<{ kind: string; expiresAt: Date; itemKey: string | null }>>;
  /** Sets the enchantment to end at `expiresAt` on `itemKey`, replacing an older one of the same kind. */
  set(playerId: number, kind: string, expiresAt: Date, itemKey: string): Promise<void>;
  remove(playerId: number, kind: string): Promise<void>;
}
