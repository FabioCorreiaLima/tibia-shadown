import type { Transaction } from "../../database/unit-of-work.js";

/** How far each of a character's items was forged (home_forge_upgrade). */
export interface ForgeRepository {
  /** Every forged item of the character, keyed by the game's item key. */
  list(playerId: number): Promise<Array<{ itemKey: string; tier: number }>>;
  /**
   * Moves the item from `from` to `from + 1`, only if it is still at `from`.
   * False when another request already changed it.
   */
  raise(playerId: number, itemKey: string, from: number, tx?: Transaction): Promise<boolean>;
}
