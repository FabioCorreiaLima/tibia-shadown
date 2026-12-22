
import type { Forged } from "./forge-rules.js";

/** How far each of a character's items was forged (home_forge_upgrade). */
export interface ForgeRepository {
  /** Every forged item of the character, keyed by the game's item key. */
  list(playerId: number): Promise<Array<{ itemKey: string } & Forged>>;
  /**
   * Moves the item from `from` to `from + 1`, only if it is still at `from`.
   * False when another request already changed it.
   */
  raise(playerId: number, itemKey: string, from: number): Promise<boolean>;
  /** Gives the item one more rarity, only if it gained `from` so far. False when another request already did. */
  raiseRarity(playerId: number, itemKey: string, from: number): Promise<boolean>;
}
