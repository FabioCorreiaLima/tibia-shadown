import type { Snapshottable } from "../../database/unit-of-work.js";
import type { ForgeRepository } from "./forge.repository.js";

export class InMemoryForgeRepository implements ForgeRepository, Snapshottable {
  private readonly tiers = new Map<string, number>();

  snapshot() {
    const copy = new Map(this.tiers);
    return () => {
      this.tiers.clear();
      for (const [k, v] of copy) this.tiers.set(k, v);
    };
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
