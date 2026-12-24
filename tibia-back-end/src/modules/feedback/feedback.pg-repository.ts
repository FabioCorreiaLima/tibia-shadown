import type { Db } from "../../database/pool.js";
import type { FeedbackKind, FeedbackRepository } from "./feedback.repository.js";

export class PgFeedbackRepository implements FeedbackRepository {
  constructor(private readonly db: Db) {}

  async add(playerId: number, kind: FeedbackKind, message: string, at: Date) {
    await this.db.query(
      `insert into home_feedback (feedback_type, message, created_at, player_id, email)
       select $2, $3, $4, p.id, u.email
       from home_player p join home_account a on a.id = p.account_id join home_customuser u on u.id = a.user_id
       where p.id = $1`,
      [playerId, kind, message, at]);
  }

  async countSince(playerId: number, since: Date) {
    const { rows } = await this.db.query<{ n: string }>(
      "select count(*) as n from home_feedback where player_id = $1 and created_at > $2", [playerId, since]);
    return Number(rows[0]?.n ?? 0);
  }
}
