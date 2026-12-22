import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { Forged } from "./forge-rules.js";
import type { ForgeRepository } from "./forge.repository.js";

export class InMemoryForgeRepository implements ForgeRepository, Snapshottable {
  private readonly tiers = new Map<string, Forged>();

  snapshot() {
    return snapshotOf(this.tiers);
  }

  async list(playerId: number) {
    const prefix = `${playerId}:`;
    return [...this.tiers.entries()]
      .filter(([key]) => key.startsWith(prefix))
      .map(([key, forged]) => ({ itemKey: key.slice(prefix.length), ...forged }));
  }

  async raise(playerId: number, itemKey: string, from: number) {
    return this.change(playerId, itemKey, "tier", from);
  }

  async raiseRarity(playerId: number, itemKey: string, from: number) {
    return this.change(playerId, itemKey, "raised", from);
  }

  private change(playerId: number, itemKey: string, what: keyof Forged, from: number) {
    const key = `${playerId}:${itemKey}`;
    const forged = this.tiers.get(key) ?? { tier: 0, raised: 0 };
    if (forged[what] !== from) return false;
    this.tiers.set(key, { ...forged, [what]: from + 1 });
    return true;
  }
}
