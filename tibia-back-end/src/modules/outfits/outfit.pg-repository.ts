import type { Db } from "../../database/pool.js";
import type { OutfitRepository } from "./outfit.repository.js";

export class PgOutfitRepository implements OutfitRepository {
  constructor(private readonly db: Db) {}

  async catalog() {
    const { rows } = await this.db.query<{ game_key: string; title: string; price_gems: number; tint: string; strength: number; vocation: string | null }>(
      "select game_key, title, price_gems, tint, strength, vocation from home_outfit where status order by game_order, game_key");
    return rows.map((r) => ({ key: r.game_key, title: r.title, priceGems: Number(r.price_gems), tint: r.tint, strength: Number(r.strength), vocation: r.vocation }));
  }

  async owned(playerId: number) {
    const { rows } = await this.db.query<{ outfit_key: string }>(
      "select outfit_key from home_player_outfit where player_id = $1 order by outfit_key", [playerId]);
    return rows.map((r) => r.outfit_key);
  }

  async grant(playerId: number, key: string) {
    const { rowCount } = await this.db.query(
      "insert into home_player_outfit (player_id, outfit_key) values ($1, $2) on conflict do nothing", [playerId, key]);
    return (rowCount ?? 0) > 0;
  }

  async wear(playerId: number, key: string) {
    await this.db.query("update home_player set outfit_name = $2 where id = $1", [playerId, key]);
  }

  async worn(playerId: number) {
    const { rows } = await this.db.query<{ outfit_name: string }>("select outfit_name from home_player where id = $1", [playerId]);
    return rows[0]?.outfit_name ?? "";
  }
}
