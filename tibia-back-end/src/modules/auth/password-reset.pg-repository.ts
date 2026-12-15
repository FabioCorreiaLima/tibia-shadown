import type { Queryable } from "../../database/pool.js";
import type { Transaction } from "../../database/unit-of-work.js";
import type { PasswordResetRepository, ResetCode } from "./password-reset.repository.js";

interface Row { id: string; user_id: string | number; code_hash: string; expires_at: Date; attempts: number }

export class PgPasswordResetRepository implements PasswordResetRepository {
  constructor(private readonly db: Queryable) {}

  async replace(code: Omit<ResetCode, "attempts">): Promise<void> {
    await this.db.query(`delete from game_password_reset where user_id = $1 and used_at is null`, [code.userId]);
    await this.db.query(
      `insert into game_password_reset (id, user_id, code_hash, expires_at) values ($1, $2, $3, $4)`,
      [code.id, code.userId, code.codeHash, code.expiresAt],
    );
  }

  async findOpen(userId: number, now: Date): Promise<ResetCode | null> {
    const { rows } = await this.db.query<Row>(
      `select id, user_id, code_hash, expires_at, attempts from game_password_reset
        where user_id = $1 and used_at is null and expires_at > $2
        order by created_at desc limit 1`,
      [userId, now],
    );
    const r = rows[0];
    return r ? { id: r.id, userId: Number(r.user_id), codeHash: r.code_hash, expiresAt: r.expires_at, attempts: r.attempts } : null;
  }

  async addAttempt(id: string): Promise<void> {
    await this.db.query(`update game_password_reset set attempts = attempts + 1 where id = $1`, [id]);
  }

  async markUsed(id: string, tx: Transaction): Promise<void> {
    await (tx ?? this.db).query(`update game_password_reset set used_at = now() where id = $1`, [id]);
  }
}
