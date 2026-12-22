import { AppError } from "./errors.js";

/**
 * Counts attempts per key (an e-mail) in this process. The limit per address
 * alone doesn't stop guesses coming from many addresses at one account.
 */
export class AttemptLimiter {
  private static readonly MAX_KEYS = 50_000;
  private readonly entries = new Map<string, { count: number; resetAt: number }>();

  constructor(
    private readonly limit: number,
    private readonly windowMs: number,
    private readonly now: () => number = Date.now,
  ) {}

  /** Counts one attempt; throws when this key already used them all. */
  hit(key: string): void {
    const now = this.now();
    const entry = this.entries.get(key);
    if (!entry || entry.resetAt <= now) {
      if (this.entries.size >= AttemptLimiter.MAX_KEYS) this.sweep(now);
      this.entries.delete(key);
      this.entries.set(key, { count: 1, resetAt: now + this.windowMs });
      return;
    }
    if (entry.count >= this.limit) throw new AppError("Too many attempts, try again later", 429, "TOO_MANY_ATTEMPTS");
    entry.count++;
  }

  forget(key: string): void {
    this.entries.delete(key);
  }

  private sweep(now: number) {
    for (const [key, entry] of this.entries) if (entry.resetAt <= now) this.entries.delete(key);
    // Still full: the oldest go first, so the memory used never grows past the cap.
    for (const key of this.entries.keys()) {
      if (this.entries.size < AttemptLimiter.MAX_KEYS) break;
      this.entries.delete(key);
    }
  }
}
