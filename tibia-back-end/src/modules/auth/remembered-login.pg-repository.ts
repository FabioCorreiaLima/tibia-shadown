import type { Db } from "../../database/pool.js";
import type { RememberedLogin, RememberedLoginRepository } from "./remembered-login.repository.js";

export class PgRememberedLoginRepository implements RememberedLoginRepository {
  constructor(private readonly db: Db) {}

  add(login: RememberedLogin, now: Date, max: number) {
    return this.db.transaction(async (client) => {
      await client.query(
        "insert into home_remembered_login (user_id, token_hash, password_mark, expires_at) values ($1, $2, $3, $4)",
        [login.userId, login.tokenHash, login.passwordMark, login.expiresAt]);
      await client.query(
        `delete from home_remembered_login
          where user_id = $1 and (expires_at <= $2 or id not in (
            select id from home_remembered_login where user_id = $1 order by id desc limit $3))`,
        [login.userId, now, max]);
    });
  }

  async use(tokenHash: string, now: Date, expiresAt: Date): Promise<RememberedLogin | null> {
    const { rows } = await this.db.query<{ user_id: number; password_mark: string }>(
      `update home_remembered_login set last_used_at = $2, expires_at = $3
        where token_hash = $1 and expires_at > $2 returning user_id, password_mark`,
      [tokenHash, now, expiresAt]);
    return rows[0] ? { userId: rows[0].user_id, tokenHash, passwordMark: rows[0].password_mark, expiresAt } : null;
  }

  async remove(tokenHash: string) {
    await this.db.query("delete from home_remembered_login where token_hash = $1", [tokenHash]);
  }
}
