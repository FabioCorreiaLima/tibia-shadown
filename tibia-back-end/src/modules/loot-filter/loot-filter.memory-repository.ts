import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { LootFilterRepository } from "./loot-filter.repository.js";

/** In-memory version for tests. */
export class InMemoryLootFilterRepository implements LootFilterRepository, Snapshottable {
  private readonly rows = new Map<number, string[]>();

  snapshot() {
    return snapshotOf(this.rows);
  }

  async list(playerId: number) {
    return [...(this.rows.get(playerId) ?? [])].sort();
  }

  async set(playerId: number, itemKey: string, ignored: boolean) {
    const others = (this.rows.get(playerId) ?? []).filter((key) => key !== itemKey);
    this.rows.set(playerId, ignored ? [...others, itemKey] : others);
  }
}
