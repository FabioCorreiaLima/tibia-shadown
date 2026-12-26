import type { Db } from "../../database/pool.js";
import type { Quest, QuestRepository } from "./quest.repository.js";

export class PgQuestRepository implements QuestRepository {
  constructor(private readonly db: Db) {}

  async list() {
    const { rows } = await this.db.query<Quest>(
      `select q.game_key as key, q.name as title, q.description, q.required_level as "requiredLevel", q.kind, q.target_key as target,
              coalesce(m.name, l.name, q.target_key) as "targetName", q.target_amount as amount, coalesce(q.gold_reward, 0) as gold,
              q.experience_reward::int as experience, coalesce(q.training_reward, 0) as training,
              coalesce((select jsonb_agg(jsonb_build_object('id', i.game_key, 'qty', coalesce(r.quantity, 1)) order by r.id)
                          from home_quest_rewards r join home_item i on i.id = r.item_id and i.game_key is not null and i.status
                         where r.quest_id = q.id), '[]'::jsonb) as items
         from home_quest q
         left join home_monster m on q.kind = 'kills' and m.game_key = q.target_key
         left join home_location l on q.kind <> 'kills' and l.game_key = q.target_key
        where q.game_key is not null
        order by q.game_order, q.id`,
    );
    return rows;
  }

  async claimed(playerId: number) {
    const { rows } = await this.db.query<{ key: string }>(
      "select ref as key from home_gold_ledger where player_id = $1 and currency = 'gold' and reason = 'quest'", [playerId]);
    return rows.map((r) => r.key);
  }
}
