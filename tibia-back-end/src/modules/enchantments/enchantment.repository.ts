import type { Transaction } from "../../database/unit-of-work.js";

/** A character's enchantments (home_enchantment): when each ends and the item it is on. */
export interface EnchantmentRepository {
  list(playerId: number, tx?: Transaction): Promise<Array<{ kind: string; expiresAt: Date; itemKey: string | null }>>;
  /** Sets the enchantment to end at `expiresAt` on `itemKey`, replacing an older one of the same kind. */
  set(playerId: number, kind: string, expiresAt: Date, itemKey: string, tx?: Transaction): Promise<void>;
  remove(playerId: number, kind: string, tx?: Transaction): Promise<void>;
}
