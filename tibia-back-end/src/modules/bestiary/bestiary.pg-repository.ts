import type { Db } from "../../database/pool.js";
import type { BestiaryMonster, BestiaryRepository, MonsterKills } from "./bestiary.repository.js";

const COLUMNS = "m.game_key as key, k.kills, k.claimed";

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
      `select ${COLUMNS} from home_monster_kills k join home_monster m on m.id = k.monster_id where k.player_id = $1`, [playerId]);
    return rows;
  }

  async add(playerId: number, kills: ReadonlyMap<string, number>) {
    // In the order of the monsters, so two hunts saved at once never wait on each other.
    const { rows } = await this.db.query<MonsterKills>(
      `with k as (
         insert into home_monster_kills (player_id, monster_id, kills)
         select $1, m.id, c.kills from unnest($2::text[], $3::int[]) as c(key, kills)
           join home_monster m on m.game_key = c.key order by m.id
         on conflict (player_id, monster_id) do update set kills = home_monster_kills.kills + excluded.kills
         returning monster_id, kills, claimed)
       select ${COLUMNS} from k join home_monster m on m.id = k.monster_id`,
      [playerId, [...kills.keys()], [...kills.values()]],
    );
    return rows;
  }

  async claim(playerId: number, key: string, claimed: number) {
    const { rowCount } = await this.db.query(
      `update home_monster_kills k set claimed = $3 from home_monster m
        where m.id = k.monster_id and m.game_key = $2 and k.player_id = $1 and k.claimed < $3`,
      [playerId, key, claimed],
    );
    return (rowCount ?? 0) > 0;
  }
}
