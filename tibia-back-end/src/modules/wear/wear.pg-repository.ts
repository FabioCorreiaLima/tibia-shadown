import type { Db } from "../../database/pool.js";
import type { WearRepository } from "./wear.repository.js";

export class PgWearRepository implements WearRepository {
  constructor(private readonly db: Db) {}

  async list(playerId: number) {
    const { rows } = await this.db.query<{ item_key: string; uses_left: number }>(
      "select item_key, uses_left from home_equipmentwear where player_id = $1 order by item_key", [playerId]);
    return rows.map((r) => ({ itemKey: r.item_key, usesLeft: r.uses_left }));
  }

  async set(playerId: number, itemKey: string, usesLeft: number) {
    await this.db.query(
      `insert into home_equipmentwear (player_id, item_key, uses_left) values ($1, $2, $3)
       on conflict (player_id, item_key) do update set uses_left = excluded.uses_left, updated_at = now()`,
      [playerId, itemKey, usesLeft]);
  }

  async clear(playerId: number, itemKeys: string[]) {
    await this.db.query("delete from home_equipmentwear where player_id = $1 and item_key = any($2)", [playerId, itemKeys]);
  }
}
