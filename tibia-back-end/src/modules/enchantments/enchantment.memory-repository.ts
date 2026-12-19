import type { Snapshottable } from "../../database/unit-of-work.js";
import type { EnchantmentRepository } from "./enchantment.repository.js";

export class InMemoryEnchantmentRepository implements EnchantmentRepository, Snapshottable {
  private readonly rows = new Map<string, { expiresAt: Date; itemKey: string | null }>();

  snapshot() {
    const copy = new Map([...this.rows].map(([k, v]) => [k, { ...v }] as const));
    return () => {
      this.rows.clear();
      for (const [k, v] of copy) this.rows.set(k, v);
    };
  }

  async list(playerId: number) {
    const prefix = `${playerId}:`;
    return [...this.rows.entries()]
      .filter(([key]) => key.startsWith(prefix))
      .map(([key, row]) => ({ kind: key.slice(prefix.length), expiresAt: row.expiresAt, itemKey: row.itemKey }));
  }

  async set(playerId: number, kind: string, expiresAt: Date, itemKey: string) {
    this.rows.set(`${playerId}:${kind}`, { expiresAt, itemKey });
  }

  async remove(playerId: number, kind: string) {
    this.rows.delete(`${playerId}:${kind}`);
  }
}
