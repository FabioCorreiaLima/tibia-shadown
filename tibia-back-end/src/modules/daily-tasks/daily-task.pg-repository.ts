import type { Db } from "../../database/pool.js";
import type { DailyTaskDefinition, DailyTaskKind, DailyTaskProgress, DailyTaskRepository } from "./daily-task.repository.js";

interface DefinitionRow {
  game_key: string; title: string; description: string; kind: DailyTaskKind;
  target: number; min_level: number; reward_gems: number;
}

export class PgDailyTaskRepository implements DailyTaskRepository {
  constructor(private readonly db: Db) {}

  async definitions(): Promise<DailyTaskDefinition[]> {
    const { rows } = await this.db.query<DefinitionRow>(
      `select game_key, title, description, kind, target, min_level, reward_gems
         from home_daily_task where active order by game_order, game_key`,
    );
    return rows.map((r) => ({
      key: r.game_key, title: r.title, description: r.description, kind: r.kind,
      target: r.target, minLevel: r.min_level, rewardGems: r.reward_gems,
    }));
  }

  async day(playerId: number, day: string): Promise<DailyTaskProgress[]> {
    const { rows } = await this.db.query<{ task_key: string; progress: number; claimed: boolean }>(
      `select task_key, progress, claimed_at is not null as claimed
         from home_daily_task_progress where player_id = $1 and day = $2 order by slot`,
      [playerId, day],
    );
    return rows.map((r) => ({ key: r.task_key, progress: r.progress, claimed: r.claimed }));
  }

  async draw(playerId: number, day: string, keys: string[]): Promise<void> {
    if (keys.length === 0) return;
    // One statement, so two requests at once can't draw two different sets.
    await this.db.query(
      `insert into home_daily_task_progress (player_id, day, task_key, slot)
       select $1, $2, k, s::smallint from unnest($3::varchar[]) with ordinality as t(k, s)
       where not exists (select 1 from home_daily_task_progress where player_id = $1 and day = $2)
       on conflict do nothing`,
      [playerId, day, keys],
    );
  }

  async addProgress(playerId: number, day: string, counted: Record<DailyTaskKind, number>): Promise<void> {
    await this.db.query(
      `update home_daily_task_progress p set progress = least(t.target, p.progress + c.amount), updated_at = now()
         from home_daily_task t join unnest($3::text[], $4::int[]) as c(kind, amount) on c.kind = t.kind and c.amount > 0
        where p.task_key = t.game_key and p.player_id = $1 and p.day = $2 and p.claimed_at is null`,
      [playerId, day, Object.keys(counted), Object.values(counted)],
    );
  }

  async claim(playerId: number, day: string, key: string): Promise<boolean> {
    const { rowCount } = await this.db.query(
      `update home_daily_task_progress p set claimed_at = now(), updated_at = now()
         from home_daily_task t
        where p.task_key = t.game_key and p.player_id = $1 and p.day = $2 and p.task_key = $3
          and p.claimed_at is null and p.progress >= t.target`,
      [playerId, day, key],
    );
    return (rowCount ?? 0) > 0;
  }
}
