import type { ForgeRepository } from "./forge.repository.js";

export class InMemoryForgeRepository implements ForgeRepository {
  private readonly tiers = new Map<string, number>();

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
