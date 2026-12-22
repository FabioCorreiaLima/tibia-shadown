import type { RememberedLogin, RememberedLoginRepository } from "./remembered-login.repository.js";

/** In-memory version for tests and for running without a database. */
export class InMemoryRememberedLoginRepository implements RememberedLoginRepository {
  logins: RememberedLogin[] = [];

  async add(login: RememberedLogin, now: Date, max: number) {
    const valid = [...this.logins, login].filter((l) => l.expiresAt > now);
    const kept = new Set(valid.filter((l) => l.userId === login.userId).slice(-max));
    this.logins = valid.filter((l) => l.userId !== login.userId || kept.has(l));
  }

  async use(tokenHash: string, now: Date, expiresAt: Date) {
    const found = this.logins.find((l) => l.tokenHash === tokenHash && l.expiresAt > now);
    if (!found) return null;
    found.expiresAt = expiresAt;
    return { ...found };
  }

  async remove(tokenHash: string) {
    this.logins = this.logins.filter((l) => l.tokenHash !== tokenHash);
  }
}
