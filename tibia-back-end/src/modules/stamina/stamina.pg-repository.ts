import type { Db } from "../../database/pool.js";
import { STAMINA_RULES } from "./stamina-rules.js";
import type { StaminaRepository, StoredStamina } from "./stamina.repository.js";

export class PgStaminaRepository implements StaminaRepository {
  constructor(private readonly db: Db) {}

  async find(playerId: number) {
    const { rows } = await this.db.query<StoredStamina>(
      `select p.stamina_amount as points, p.stamina_updated_at as "updatedAt",
              (select max(u.last_used_day)::text from home_playerpotionusage u join home_item i on i.id = u.item_id
                where u.player_id = p.id and i.game_key = $2) as "potionDay"
         from home_player p where p.id = $1`,
      [playerId, STAMINA_RULES.potion.item]);
    return rows[0] ?? null;
  }

  async save(playerId: number, { points, updatedAt }: StoredStamina) {
    await this.db.query("update home_player set stamina_amount = $2, stamina_updated_at = $3 where id = $1", [playerId, points, updatedAt]);
  }

  async drankPotion(playerId: number, item: string, day: string) {
    // The site's table has no unique key for (player, item).
    await this.db.query(
      `with used as (
         update home_playerpotionusage u set total_used = u.total_used + 1, last_used_day = $3
           from home_item i where i.id = u.item_id and i.game_key = $2 and u.player_id = $1 returning u.id)
       insert into home_playerpotionusage (player_id, item_id, total_used, last_used_day)
       select $1, i.id, 1, $3 from home_item i where i.game_key = $2 and not exists (select 1 from used)`,
      [playerId, item, day]);
  }
}
