/** A character's enchantments (home_enchantment): the item each is on and the uses left. */
export interface EnchantmentRepository {
  list(playerId: number): Promise<Array<{ kind: string; usesLeft: number; itemKey: string | null }>>;
  /** Puts the enchantment on `itemKey` with that many uses, replacing an older one of the same kind. */
  set(playerId: number, kind: string, usesLeft: number, itemKey: string): Promise<void>;
  remove(playerId: number, kind: string): Promise<void>;
}
