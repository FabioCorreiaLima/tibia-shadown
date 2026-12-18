import type { EnchantmentRepository } from "./enchantment.repository.js";

export class InMemoryEnchantmentRepository implements EnchantmentRepository {
  private readonly rows = new Map<string, Date>();

  async list(playerId: number) {
    const prefix = `${playerId}:`;
    return [...this.rows.entries()]
      .filter(([key]) => key.startsWith(prefix))
      .map(([key, expiresAt]) => ({ kind: key.slice(prefix.length), expiresAt }));
  }

  async set(playerId: number, kind: string, expiresAt: Date) {
    this.rows.set(`${playerId}:${kind}`, expiresAt);
  }
}
