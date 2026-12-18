import type { Db } from "../../database/pool.js";
import type { DailyCreature, DailyCreatureRepository } from "./daily-creature.repository.js";

export class PgDailyCreatureRepository implements DailyCreatureRepository {
  constructor(private readonly db: Db) {}

  async list(): Promise<DailyCreature[]> {
    const { rows } = await this.db.query<{ family: string; name: string; description: string; experience_multiplier: string }>(
      `select family, name, description, experience_multiplier
         from home_daily_creature where active order by game_order, family`,
    );
    return rows.map((r) => ({
      family: r.family, name: r.name, description: r.description,
      experienceMultiplier: Number(r.experience_multiplier),
    }));
  }
}
