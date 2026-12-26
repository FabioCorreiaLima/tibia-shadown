import type { Db } from "../../database/pool.js";
import type { Skill } from "./skill-rules.js";
import type { SkillRepository } from "./skill.repository.js";

const COLUMNS: Record<Skill, string> = { attack: "skill_attack", defense: "skill_defense" };

export class PgSkillRepository implements SkillRepository {
  constructor(private readonly db: Db) {}

  async points(playerId: number) {
    const { rows } = await this.db.query<{ points: number }>(
      "select coalesce(training_points, 0) as points from home_player where id = $1", [playerId]);
    return rows[0]?.points ?? 0;
  }

  async add(playerId: number, amount: number) {
    const { rows } = await this.db.query<{ points: number }>(
      "update home_player set training_points = coalesce(training_points, 0) + $2 where id = $1 returning training_points as points", [playerId, amount]);
    return rows[0]?.points ?? 0;
  }

  async train(playerId: number, skill: Skill, value: number, cost: number) {
    const { rowCount } = await this.db.query(
      `update home_player set ${COLUMNS[skill]} = $2, training_points = training_points - $3 where id = $1 and training_points >= $3`,
      [playerId, value, cost]);
    return (rowCount ?? 0) > 0;
  }
}
