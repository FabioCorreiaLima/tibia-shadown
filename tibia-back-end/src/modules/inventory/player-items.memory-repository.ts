import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import { cloneItems, starterKit, type BagStack, type PlayerItems } from "./bag.js";
import type { PlayerItemsRepository } from "./player-items.repository.js";

/** Tests' copy: a character nobody touched yet holds the starter kit, as a new one does in the database. */
export class InMemoryPlayerItemsRepository implements PlayerItemsRepository, Snapshottable {
  readonly byPlayer = new Map<number, PlayerItems>();
  readonly destroyed: { playerId: number; name: string; qty: number }[] = [];

  snapshot() {
    return snapshotOf(this.byPlayer, this.destroyed);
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

  async destroy(playerId: number, change: (items: PlayerItems) => BagStack, nameOf: (key: string) => string) {
    const done = await this.update(playerId, change);
    this.destroyed.push({ playerId, name: nameOf(done.result.id), qty: done.result.qty });
    return done;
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
