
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
  /**
   * Counts one try and returns the open code; null when there is none, it
   * expired or its tries ran out. One step, so tries sent at once all count.
   */
  takeAttempt(userId: number, now: Date, max: number): Promise<ResetCode | null>;
  /** Ends the code; false when it was already used. */
  markUsed(id: string): Promise<boolean>;
}

export class InMemoryPasswordResetRepository implements PasswordResetRepository {
  readonly codes: (ResetCode & { usedAt: Date | null })[] = [];

  async replace(code: Omit<ResetCode, "attempts">): Promise<void> {
    for (let i = this.codes.length - 1; i >= 0; i--) {
      if (this.codes[i]!.userId === code.userId && !this.codes[i]!.usedAt) this.codes.splice(i, 1);
    }
    this.codes.push({ ...code, attempts: 0, usedAt: null });
  }

  async takeAttempt(userId: number, now: Date, max: number): Promise<ResetCode | null> {
    const open = this.codes.findLast((c) => c.userId === userId && !c.usedAt && c.expiresAt > now && c.attempts < max);
    if (!open) return null;
    open.attempts += 1;
    return { ...open };
  }

  async markUsed(id: string): Promise<boolean> {
    const open = this.codes.find((c) => c.id === id && !c.usedAt);
    if (open) open.usedAt = new Date();
    return open !== undefined;
  }
}
