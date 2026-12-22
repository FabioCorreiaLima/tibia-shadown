import type { Db } from "../../database/pool.js";
import type { EnchantmentRepository } from "./enchantment.repository.js";

export class PgEnchantmentRepository implements EnchantmentRepository {
  constructor(private readonly db: Db) {}

  async list(playerId: number) {
    const { rows } = await this.db.query<{ kind: string; uses_left: number | null; item_key: string | null }>(
      "select kind, uses_left, item_key from home_enchantment where player_id = $1 order by kind", [playerId]);
    return rows.map((r) => ({ kind: r.kind, usesLeft: r.uses_left ?? 0, itemKey: r.item_key }));
  }

  async set(playerId: number, kind: string, usesLeft: number, itemKey: string) {
    // expires_at is from when they lasted hours (before migration 035); nothing reads it any more.
    await this.db.query(
      `insert into home_enchantment (player_id, kind, expires_at, uses_left, item_key) values ($1, $2, now(), $3, $4)
       on conflict (player_id, kind) do update set uses_left = excluded.uses_left, item_key = excluded.item_key`,
      [playerId, kind, usesLeft, itemKey]);
  }

  async remove(playerId: number, kind: string) {
    await this.db.query("delete from home_enchantment where player_id = $1 and kind = $2", [playerId, kind]);
  }
}
