import type { Db } from "../../database/pool.js";
import type { WearRepository } from "./wear.repository.js";

export class PgWearRepository implements WearRepository {
  constructor(private readonly db: Db) {}

  async list(playerId: number) {
    const { rows } = await this.db.query<{ item_key: string; uses_left: number }>(
      "select item_key, uses_left from home_equipmentwear where player_id = $1 order by item_key", [playerId]);
    return rows.map((r) => ({ itemKey: r.item_key, usesLeft: r.uses_left }));
  }

  async save(playerId: number, items: { itemKey: string; usesLeft: number }[]) {
    if (items.length === 0) return;
    await this.db.query(
      `insert into home_equipmentwear (player_id, item_key, uses_left)
       select $1, u.item_key, u.uses_left from unnest($2::text[], $3::int[]) as u(item_key, uses_left)
       on conflict (player_id, item_key) do update set uses_left = excluded.uses_left, updated_at = now()`,
      [playerId, items.map((i) => i.itemKey), items.map((i) => i.usesLeft)]);
  }

  async clear(playerId: number, itemKeys: string[]) {
    await this.db.query("delete from home_equipmentwear where player_id = $1 and item_key = any($2)", [playerId, itemKeys]);
  }
}
