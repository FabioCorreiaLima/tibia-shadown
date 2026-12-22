import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { ForgeRepository } from "./forge.repository.js";

export class InMemoryForgeRepository implements ForgeRepository, Snapshottable {
  private readonly tiers = new Map<string, number>();

  snapshot() {
    return snapshotOf(this.tiers);
  }

  async list(playerId: number) {
    const prefix = `${playerId}:`;
    return [...this.tiers.entries()]
      .filter(([key]) => key.startsWith(prefix))
      .map(([key, tier]) => ({ itemKey: key.slice(prefix.length), tier }));
  }

  async raise(playerId: number, itemKey: string, from: number) {
    const key = `${playerId}:${itemKey}`;
    if ((this.tiers.get(key) ?? 0) !== from) return false;
    this.tiers.set(key, from + 1);
    return true;
  }
}
