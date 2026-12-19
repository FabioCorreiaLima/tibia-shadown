import type { Db } from "../../database/pool.js";
import type { Transaction } from "../../database/unit-of-work.js";
import type { EnchantmentRepository } from "./enchantment.repository.js";

export class PgEnchantmentRepository implements EnchantmentRepository {
  constructor(private readonly db: Db) {}

  async list(playerId: number, tx?: Transaction) {
    const { rows } = await (tx ?? this.db).query<{ kind: string; expires_at: Date; item_key: string | null }>(
      "select kind, expires_at, item_key from home_enchantment where player_id = $1 order by kind", [playerId]);
    return rows.map((r) => ({ kind: r.kind, expiresAt: r.expires_at, itemKey: r.item_key }));
  }

  async set(playerId: number, kind: string, expiresAt: Date, itemKey: string, tx?: Transaction) {
    await (tx ?? this.db).query(
      `insert into home_enchantment (player_id, kind, expires_at, item_key) values ($1, $2, $3, $4)
       on conflict (player_id, kind) do update set expires_at = excluded.expires_at, item_key = excluded.item_key`,
      [playerId, kind, expiresAt, itemKey]);
  }

  async remove(playerId: number, kind: string, tx?: Transaction) {
    await (tx ?? this.db).query("delete from home_enchantment where player_id = $1 and kind = $2", [playerId, kind]);
  }
}
