import type { Snapshottable } from "../../database/unit-of-work.js";
import { cloneItems, starterKit, type PlayerItems } from "./bag.js";
import type { PlayerItemsRepository } from "./player-items.repository.js";

/** Tests' copy: a character nobody touched yet holds the starter kit, as a new one does in the database. */
export class InMemoryPlayerItemsRepository implements PlayerItemsRepository, Snapshottable {
  readonly byPlayer = new Map<number, PlayerItems>();

  snapshot() {
    const saved = new Map([...this.byPlayer].map(([id, items]) => [id, cloneItems(items)]));
    return () => {
      this.byPlayer.clear();
      for (const [id, items] of saved) this.byPlayer.set(id, items);
    };
  }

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
