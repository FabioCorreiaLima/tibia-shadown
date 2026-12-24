import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { WearRepository } from "./wear.repository.js";

/** In-memory version for tests. */
export class InMemoryWearRepository implements WearRepository, Snapshottable {
  private readonly rows = new Map<string, number>();

  snapshot() {
    return snapshotOf(this.rows);
  }

  async list(playerId: number) {
    const prefix = `${playerId}:`;
    return [...this.rows].filter(([key]) => key.startsWith(prefix))
      .map(([key, usesLeft]) => ({ itemKey: key.slice(prefix.length), usesLeft }));
  }

  async save(playerId: number, items: { itemKey: string; usesLeft: number }[]) {
    for (const { itemKey, usesLeft } of items) this.rows.set(`${playerId}:${itemKey}`, usesLeft);
  }

  async clear(playerId: number, itemKeys: string[]) {
    for (const key of itemKeys) this.rows.delete(`${playerId}:${key}`);
  }
}
