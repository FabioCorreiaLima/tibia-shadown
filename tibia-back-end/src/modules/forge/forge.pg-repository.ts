import type { Db } from "../../database/pool.js";
import type { ForgeRepository } from "./forge.repository.js";

export class PgForgeRepository implements ForgeRepository {
  constructor(private readonly db: Db) {}

  async list(playerId: number) {
    const { rows } = await this.db.query<{ item_key: string; tier: number; rarities_gained: number | null }>(
      "select item_key, tier, rarities_gained from home_forge_upgrade where player_id = $1 order by item_key", [playerId]);
    return rows.map((r) => ({ itemKey: r.item_key, tier: r.tier, raised: r.rarities_gained ?? 0 }));
  }

  async raise(playerId: number, itemKey: string, from: number) {
    const q = this.db;
    // The first forge of an item inserts it; later ones move it only from the tier read before.
    if (from === 0) {
      const { rowCount } = await q.query(
        `insert into home_forge_upgrade (player_id, item_key, tier) values ($1, $2, 1)
         on conflict (player_id, item_key) do nothing`, [playerId, itemKey]);
      return (rowCount ?? 0) > 0;
    }
    const { rowCount } = await q.query(
      `update home_forge_upgrade set tier = tier + 1, updated_at = now()
       where player_id = $1 and item_key = $2 and tier = $3`, [playerId, itemKey, from]);
    return (rowCount ?? 0) > 0;
  }

  async raiseRarity(playerId: number, itemKey: string, from: number) {
    const { rowCount } = await this.db.query(
      `update home_forge_upgrade set rarities_gained = $3 + 1, updated_at = now()
       where player_id = $1 and item_key = $2 and coalesce(rarities_gained, 0) = $3`, [playerId, itemKey, from]);
    return (rowCount ?? 0) > 0;
  }
}
