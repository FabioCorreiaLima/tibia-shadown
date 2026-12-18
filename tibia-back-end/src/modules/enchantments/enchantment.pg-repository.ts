import type { Db } from "../../database/pool.js";
import type { EnchantmentRepository } from "./enchantment.repository.js";

export class PgEnchantmentRepository implements EnchantmentRepository {
  constructor(private readonly db: Db) {}

  async list(playerId: number) {
    const { rows } = await this.db.query<{ kind: string; expires_at: Date }>(
      "select kind, expires_at from home_enchantment where player_id = $1 order by kind", [playerId]);
    return rows.map((r) => ({ kind: r.kind, expiresAt: r.expires_at }));
  }

  async set(playerId: number, kind: string, expiresAt: Date) {
    await this.db.query(
      `insert into home_enchantment (player_id, kind, expires_at) values ($1, $2, $3)
       on conflict (player_id, kind) do update set expires_at = excluded.expires_at`,
      [playerId, kind, expiresAt]);
  }
}
