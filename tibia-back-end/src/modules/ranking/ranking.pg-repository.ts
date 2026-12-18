import type { Queryable } from "../../database/pool.js";
import type { LevelRange, RankedPlayer, RankingRepository } from "./ranking.repository.js";

/** Same order everywhere, so a position never depends on the page. */
const ORDER = "p.level desc, p.experience desc, p.id asc";

export class PgRankingRepository implements RankingRepository {
  constructor(private readonly db: Queryable) {}

  async list(range: LevelRange, limit: number, offset: number) {
    const total = await this.db.query<{ n: number }>(
      `select count(*)::int as n from home_player p
        where p.level >= $1 and ($2::int is null or p.level <= $2::int)`,
      [range.min, range.max],
    );
    const { rows } = await this.db.query<{ id: string; name: string; level: number; vocation: string | null }>(
      `select p.id, p.name, p.level, v.name as vocation
         from home_player p left join home_vocation v on v.id = p.vocation_id
        where p.level >= $1 and ($2::int is null or p.level <= $2::int)
        order by ${ORDER} limit $3 offset $4`,
      [range.min, range.max, limit, offset],
    );
    const items: RankedPlayer[] = rows.map((r, i) => ({
      position: offset + i + 1, playerId: Number(r.id), name: r.name, level: r.level, vocation: r.vocation,
    }));
    return { items, total: total.rows[0]!.n };
  }

  async positionOf(playerId: number, range: LevelRange) {
    // Everyone in the range who comes before the character in ORDER, plus one.
    const { rows } = await this.db.query<{ position: number }>(
      `select (select count(*)::int from home_player o
                where o.level >= $2 and ($3::int is null or o.level <= $3::int)
                  and (o.level > p.level
                       or (o.level = p.level and o.experience > p.experience)
                       or (o.level = p.level and o.experience = p.experience and o.id < p.id))) + 1 as position
         from home_player p
        where p.id = $1 and p.level >= $2 and ($3::int is null or p.level <= $3::int)`,
      [playerId, range.min, range.max],
    );
    return rows[0]?.position ?? null;
  }
}
