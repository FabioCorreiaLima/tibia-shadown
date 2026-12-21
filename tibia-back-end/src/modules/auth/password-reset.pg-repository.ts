import type { Queryable } from "../../database/pool.js";
import type { Transaction } from "../../database/unit-of-work.js";
import type { PasswordResetRepository, ResetCode } from "./password-reset.repository.js";

interface Row {
  id: string | number; reset_code_id: string; reset_code_hash: string; reset_expires_at: Date; reset_attempts: number;
}

export class PgPasswordResetRepository implements PasswordResetRepository {
  constructor(private readonly db: Queryable) {}

  async replace(code: Omit<ResetCode, "attempts">): Promise<void> {
    await this.db.query(
      `update home_customuser
          set reset_code_id = $1, reset_code_hash = $3, reset_expires_at = $4, reset_attempts = 0
        where id = $2`,
      [code.id, code.userId, code.codeHash, code.expiresAt],
    );
  }

  async findOpen(userId: number, now: Date): Promise<ResetCode | null> {
    const { rows } = await this.db.query<Row>(
      `select id, reset_code_id, reset_code_hash, reset_expires_at, reset_attempts from home_customuser
        where id = $1 and reset_code_id is not null and reset_expires_at > $2`,
      [userId, now],
    );
    const r = rows[0];
    return r
      ? { id: r.reset_code_id, userId: Number(r.id), codeHash: r.reset_code_hash, expiresAt: r.reset_expires_at, attempts: r.reset_attempts }
      : null;
  }

  async addAttempt(id: string): Promise<void> {
    await this.db.query(`update home_customuser set reset_attempts = reset_attempts + 1 where reset_code_id = $1`, [id]);
  }

  /** A used code is erased, so it cannot be used again. */
  async markUsed(id: string, tx: Transaction): Promise<void> {
    await (tx ?? this.db).query(
      `update home_customuser
          set reset_code_id = null, reset_code_hash = null, reset_expires_at = null, reset_attempts = null
        where reset_code_id = $1`,
      [id],
    );
  }
}
