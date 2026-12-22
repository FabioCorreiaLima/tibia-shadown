import type { Queryable } from "../../database/pool.js";
import type { LootTableRepository, StageCreature } from "./loot-table.repository.js";

export class PgLootTableRepository implements LootTableRepository {
  constructor(private readonly db: Queryable) {}

  async forStage(stageId: string): Promise<StageCreature[]> {
    const { rows } = await this.db.query<{
      key: string; name: string; race: string | null; quantity: number;
      item: string | null; drop_chance: number; drop_min: number; drop_max: number; any_level: boolean | null;
    }>(
      `select m.game_key as key, m.name, m.race, lm.quantity, i.game_key as item, x.drop_chance, x.drop_min, x.drop_max, x.any_level
         from home_location l
         join home_locationmonster lm on lm.location_id = l.id
         join home_monster m on m.id = lm.monster_id and m.game_key is not null and m.status
         left join (home_monsterloot x join home_item i on i.id = x.item_id and i.game_key is not null) on x.monster_id = m.id
        where l.game_key = $1 order by lm.id, i.game_key`,
      [stageId],
    );
    const creatures = new Map<string, StageCreature>();
    for (const r of rows) {
      let creature = creatures.get(r.key);
      if (!creature) {
        creature = { key: r.key, name: r.name, family: r.race ?? "", boss: r.race === "boss", quantity: r.quantity, items: [] };
        creatures.set(r.key, creature);
      }
      if (r.item !== null) {
        creature.items.push({ id: r.item, weight: r.drop_chance, min: r.drop_min, max: r.drop_max, anyLevel: r.any_level === true });
      }
    }
    return [...creatures.values()];
  }
}
