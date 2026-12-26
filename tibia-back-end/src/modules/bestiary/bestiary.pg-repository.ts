import type { Db } from "../../database/pool.js";
import type { BestiaryMonster, BestiaryRepository, MonsterKills } from "./bestiary.repository.js";

export class PgBestiaryRepository implements BestiaryRepository {
  constructor(private readonly db: Db) {}

  async monsters() {
    const { rows } = await this.db.query<BestiaryMonster>(
      `select m.game_key as key, m.name, min(l.level_requirement)::int as level
         from home_monster m
         join home_locationmonster lm on lm.monster_id = m.id and lm.quantity > 0
         join home_location l on l.id = lm.location_id and l.game_key is not null and l.status
        where m.game_key is not null and m.status and m.race is distinct from 'boss'
        group by m.id order by level, m.name`,
    );
    return rows;
  }

  async kills(playerId: number) {
    const { rows } = await this.db.query<MonsterKills>(
      `with paid as (
         select split_part(ref, ':', 1) as key, count(*)::int as steps from home_gold_ledger
          where player_id = $1 and currency = 'gold' and reason = 'bestiary' group by 1)
       select m.game_key as key, k.total_kills::int as kills, coalesce(paid.steps, 0) as claimed
         from home_monsterkillcount k
         join home_monster m on m.id = k.monster_id and m.game_key is not null
         left join paid on paid.key = m.game_key
        where k.player_id = $1`,
      [playerId],
    );
    return rows;
  }

  async add(playerId: number, kills: ReadonlyMap<string, number>) {
    // In the order of the monsters, so two hunts saved at once never wait on each other.
    const { rows } = await this.db.query<{ key: string; kills: number }>(
      `with k as (
         insert into home_monsterkillcount (player_id, monster_id, total_kills)
         select $1, m.id, c.kills from unnest($2::text[], $3::int[]) as c(key, kills)
           join home_monster m on m.game_key = c.key order by m.id
         on conflict (monster_id, player_id) do update set total_kills = home_monsterkillcount.total_kills + excluded.total_kills
         returning monster_id, total_kills)
       select m.game_key as key, k.total_kills::int as kills from k join home_monster m on m.id = k.monster_id`,
      [playerId, [...kills.keys()], [...kills.values()]],
    );
    return rows;
  }
}
