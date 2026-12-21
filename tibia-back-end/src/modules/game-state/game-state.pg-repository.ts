import type { Db } from "../../database/pool.js";
import { withTransaction } from "../../database/pool.js";
import type { GameStateRepository } from "./game-state.repository.js";

export class PgGameStateRepository implements GameStateRepository {
  constructor(private readonly db: Db) {}

  async talents(playerId: number): Promise<string[]> {
    const { rows } = await this.db.query<{ talent_key: string }>(
      "select talent_key from home_player_talent where player_id = $1 order by game_order", [playerId],
    );
    return rows.map((r) => r.talent_key);
  }

  async saveTalents(playerId: number, talents: string[]): Promise<void> {
    await withTransaction(this.db, async (client) => {
      // One save of a character at a time; two at once would mix their lists.
      await client.query("select 1 from home_player where id = $1 for update", [playerId]);
      await client.query("delete from home_player_talent where player_id = $1 and talent_key <> all($2::text[])", [playerId, talents]);
      await client.query(
        `insert into home_player_talent (player_id, talent_key, game_order)
         select $1, t.key, t.ord from unnest($2::text[]) with ordinality as t(key, ord)
         on conflict (player_id, talent_key) do update set game_order = excluded.game_order`,
        [playerId, talents],
      );
    });
  }

  async learnedSpells(playerId: number): Promise<string[]> {
    const { rows } = await this.db.query<{ name: string }>(
      `select s.name from home_spellsplayer sp join home_spells s on s.id = sp.spell_id
        where sp.player_id = $1 and sp.status order by s.level, s.name`, [playerId],
    );
    return rows.map((r) => r.name);
  }
}
