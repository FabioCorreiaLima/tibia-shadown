import type { Transaction } from "../../database/unit-of-work.js";
import type { PlayerItems } from "./bag.js";

/**
 * A character's bag and gear as the game plays them, kept in home_inventoryitem
 * and home_equipmentitem. `update` reads, changes and writes in one go, so two
 * changes to the same character never mix.
 */
export interface PlayerItemsRepository {
  load(playerId: number): Promise<PlayerItems>;
  /** With `tx`, as one step of that transaction. */
  update<T>(playerId: number, change: (items: PlayerItems) => T, tx?: Transaction): Promise<{ items: PlayerItems; result: T }>;
}
