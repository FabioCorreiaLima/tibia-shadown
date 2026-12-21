import type { Transaction } from "../../database/unit-of-work.js";

export interface ResetCode {
  id: string;
  userId: number;
  codeHash: string;
  expiresAt: Date;
  attempts: number;
}

/** Storage contract for reset codes (the reset_* columns of home_customuser: one open code per user). */
export interface PasswordResetRepository {
  /** Drops the user's unused codes and stores a new one. */
  replace(code: Omit<ResetCode, "attempts">): Promise<void>;
  /** The newest unused code that has not expired. */
  findOpen(userId: number, now: Date): Promise<ResetCode | null>;
  addAttempt(id: string): Promise<void>;
  markUsed(id: string, tx: Transaction): Promise<void>;
}

export class InMemoryPasswordResetRepository implements PasswordResetRepository {
  readonly codes: (ResetCode & { usedAt: Date | null })[] = [];

  async replace(code: Omit<ResetCode, "attempts">): Promise<void> {
    for (let i = this.codes.length - 1; i >= 0; i--) {
      if (this.codes[i]!.userId === code.userId && !this.codes[i]!.usedAt) this.codes.splice(i, 1);
    }
    this.codes.push({ ...code, attempts: 0, usedAt: null });
  }

  async findOpen(userId: number, now: Date): Promise<ResetCode | null> {
    const open = this.codes.filter((c) => c.userId === userId && !c.usedAt && c.expiresAt > now);
    return open.at(-1) ?? null;
  }

  async addAttempt(id: string): Promise<void> {
    const c = this.codes.find((x) => x.id === id);
    if (c) c.attempts += 1;
  }

  async markUsed(id: string): Promise<void> {
    const c = this.codes.find((x) => x.id === id);
    if (c) c.usedAt = new Date();
  }
}
