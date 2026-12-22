import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { EnchantmentRepository } from "./enchantment.repository.js";

export class InMemoryEnchantmentRepository implements EnchantmentRepository, Snapshottable {
  private readonly rows = new Map<string, { usesLeft: number; itemKey: string | null }>();

  snapshot() {
    return snapshotOf(this.rows);
  }

  async list(playerId: number) {
    const prefix = `${playerId}:`;
    return [...this.rows.entries()]
      .filter(([key]) => key.startsWith(prefix))
      .map(([key, row]) => ({ kind: key.slice(prefix.length), usesLeft: row.usesLeft, itemKey: row.itemKey }));
  }

  async set(playerId: number, kind: string, usesLeft: number, itemKey: string) {
    this.rows.set(`${playerId}:${kind}`, { usesLeft, itemKey });
  }

  async remove(playerId: number, kind: string) {
    this.rows.delete(`${playerId}:${kind}`);
  }
}
