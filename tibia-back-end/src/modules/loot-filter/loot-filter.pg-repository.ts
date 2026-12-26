import type { Db } from "../../database/pool.js";
import type { LootFilterRepository } from "./loot-filter.repository.js";

export class PgLootFilterRepository implements LootFilterRepository {
  constructor(private readonly db: Db) {}

  async list(playerId: number) {
    const { rows } = await this.db.query<{ key: string }>(
      `select i.game_key as key from home_ignoredloot x join home_item i on i.id = x.item_id
        where x.player_id = $1 and i.game_key is not null order by i.game_key`, [playerId]);
    return rows.map((r) => r.key);
  }

  async set(playerId: number, itemKey: string, ignored: boolean) {
    await this.db.query(ignored
      ? "insert into home_ignoredloot (item_id, player_id) select id, $1 from home_item where game_key = $2 on conflict (item_id, player_id) do nothing"
      : "delete from home_ignoredloot where player_id = $1 and item_id = (select id from home_item where game_key = $2)",
    [playerId, itemKey]);
  }
}
