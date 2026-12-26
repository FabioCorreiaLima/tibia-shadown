import type { Db } from "../../database/pool.js";
import type { StaminaRepository, StoredStamina } from "./stamina.repository.js";

export class PgStaminaRepository implements StaminaRepository {
  constructor(private readonly db: Db) {}

  async find(playerId: number) {
    const { rows } = await this.db.query<{ points: number; updated_at: Date; potion_day: string | null }>(
      "select stamina_amount as points, stamina_updated_at as updated_at, stamina_potion_day::text as potion_day from home_player where id = $1", [playerId]);
    return rows[0] ? { points: rows[0].points, updatedAt: rows[0].updated_at, potionDay: rows[0].potion_day } : null;
  }

  async save(playerId: number, { points, updatedAt, potionDay }: StoredStamina) {
    await this.db.query(
      "update home_player set stamina_amount = $2, stamina_updated_at = $3, stamina_potion_day = $4 where id = $1", [playerId, points, updatedAt, potionDay]);
  }
}
