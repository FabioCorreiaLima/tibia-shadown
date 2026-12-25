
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
