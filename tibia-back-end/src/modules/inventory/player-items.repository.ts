import type { BagStack, PlayerItems } from "./bag.js";

/**
 * A character's bag and gear as the game plays them, kept in home_inventoryitem
 * and home_equipmentitem. `update` reads, changes and writes in one go, so two
 * changes to the same character never mix.
 */
export interface PlayerItemsRepository {
  load(playerId: number): Promise<PlayerItems>;
  update<T>(playerId: number, change: (items: PlayerItems) => T): Promise<{ items: PlayerItems; result: T }>;
  /** Like `update`, for a change that destroys an item: it also goes to home_itemdestroylog, under its name. */
  destroy(playerId: number, change: (items: PlayerItems) => BagStack, nameOf: (key: string) => string): Promise<{ items: PlayerItems; result: BagStack }>;
}
