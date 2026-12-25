import type { PasswordResetRepository, ResetCode } from "./password-reset.repository.js";

/** Reset codes kept in memory, for the tests. */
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
