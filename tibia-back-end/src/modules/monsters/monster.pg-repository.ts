import type { Queryable } from "../../database/pool.js";
import { offsetOf, type Page } from "../../shared/http/pagination.js";
import type { LootEntry, Monster, MonsterDetails, MonsterFilter, MonsterRepository } from "./monster.repository.js";
import { containing } from "../../shared/text.js";

interface MonsterRow {
  id: number; name: string; health: number; attack: number | null; defense: number | null;
  experience_reward: number | null; gold: number | null; race: string | null; image: string | null;
  description?: string | null; behaviour?: string | null; strong?: string | null; weakness?: string | null; immune?: string | null;
}

const BASE = "id, name, health, attack, defense, experience_reward, gold, race, image";

const toMonster = (r: MonsterRow): Monster => ({
  id: r.id, name: r.name, health: r.health, attack: r.attack, defense: r.defense,
  experience: r.experience_reward, gold: r.gold, race: r.race, image: r.image,
});

export class PgMonsterRepository implements MonsterRepository {
  constructor(private readonly db: Queryable) {}

  async list(filter: MonsterFilter): Promise<Page<Monster>> {
    const params: unknown[] = [];
    let where = "status = true";
    if (filter.search) {
      params.push(containing(filter.search));
      where += ` and name ilike $1`;
    }
    const total = await this.db.query<{ n: number }>(`select count(*)::int as n from home_monster where ${where}`, params);
    params.push(filter.pageSize, offsetOf(filter));
    const { rows } = await this.db.query<MonsterRow>(
      `select ${BASE} from home_monster where ${where} order by health, name limit $${params.length - 1} offset $${params.length}`,
      params,
    );
    return { items: rows.map(toMonster), page: filter.page, pageSize: filter.pageSize, total: total.rows[0]!.n };
  }

  async findById(id: number): Promise<MonsterDetails | null> {
    const { rows } = await this.db.query<MonsterRow>(
      `select ${BASE}, description, behaviour, strong, weakness, immune from home_monster where id = $1`, [id],
    );
    const r = rows[0];
    if (!r) return null;
    return {
      ...toMonster(r),
      description: r.description ?? null, behaviour: r.behaviour ?? null,
      strong: r.strong ?? null, weakness: r.weakness ?? null, immune: r.immune ?? null,
    };
  }

  async listLoot(monsterId: number): Promise<LootEntry[]> {
    const { rows } = await this.db.query<{
      item_id: number; name: string; item_type: string; image: string | null; drop_chance: number; drop_min: number; drop_max: number;
    }>(
      `select l.item_id, i.name, i.item_type, i.image, l.drop_chance, l.drop_min, l.drop_max
         from home_monsterloot l join home_item i on i.id = l.item_id
        where l.monster_id = $1 order by l.drop_chance desc`,
      [monsterId],
    );
    return rows.map((r) => ({
      item: { id: r.item_id, name: r.name, type: r.item_type, image: r.image },
      chance: r.drop_chance, min: r.drop_min, max: r.drop_max,
    }));
  }
}
