import { cloneItems, starterKit, type PlayerItems } from "./bag.js";
import type { PlayerItemsRepository } from "./player-items.repository.js";

/** Tests' copy: a character nobody touched yet holds the starter kit, as a new one does in the database. */
export class InMemoryPlayerItemsRepository implements PlayerItemsRepository {
  readonly byPlayer = new Map<number, PlayerItems>();

  async load(playerId: number): Promise<PlayerItems> {
    return cloneItems(this.current(playerId));
  }

  async update<T>(playerId: number, change: (items: PlayerItems) => T) {
    const items = cloneItems(this.current(playerId));
    const result = change(items);
    this.byPlayer.set(playerId, items);
    return { items: cloneItems(items), result };
  }

  private current(playerId: number): PlayerItems {
    let items = this.byPlayer.get(playerId);
    if (!items) {
      items = starterKit();
      this.byPlayer.set(playerId, items);
    }
    return items;
  }
}
