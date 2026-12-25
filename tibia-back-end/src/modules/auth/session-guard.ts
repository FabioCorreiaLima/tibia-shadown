import { ForbiddenError, UnauthorizedError } from "../../shared/errors.js";
import type { UserRecord } from "./auth.types.js";
import { assertCanPlay, passwordMark, type SessionClaims } from "./session.js";
import type { UserRepository } from "./user.repository.js";

/** How long a session is trusted before its user is read again; bans and passwords changed on the site take at most this. */
const RECHECK_MS = 30_000;
const MAX_CHECKED = 10_000;

/** Checks on every request that a token still stands, without reading its user from the database each time. */
export class SessionGuard {
  /** Goes up on every `forget`, so a read that began before it is not kept. */
  private forgotten = 0;
  private readonly checked = new Map<number, { user: UserRecord | null; until: number }>();

  constructor(private readonly users: UserRepository, private readonly now: () => number = Date.now) {}

  /**
   * Throws unless this token's user still exists, may play and has the same
   * password as when it was issued. Keeps the network it is playing from.
   */
  async assertSession(claims: SessionClaims, address: string): Promise<void> {
    const user = await this.checkedUser(Number(claims.sub));
    if (!user || user.accountId !== claims.accountId || passwordMark(user.passwordHash) !== claims.pwd) {
      throw new UnauthorizedError("Sign in again");
    }
    assertCanPlay(user, this.now());
    if (user.lastAddress !== address) {
      user.lastAddress = address;
      await this.users.setLastAddress(user.id, address);
    }
  }

  /** Throws unless this user is a game master. */
  async assertGm(userId: number): Promise<void> {
    if (!(await this.checkedUser(userId))?.isGm) throw new ForbiddenError("Only a GM can do this");
  }

  /** Reads this user again on the next request, after a change made here. */
  forget(userId: number) {
    this.forgotten++;
    this.checked.delete(userId);
  }

  private async checkedUser(userId: number): Promise<UserRecord | null> {
    const now = this.now();
    const known = this.checked.get(userId);
    if (known && known.until > now) return known.user;
    const before = this.forgotten;
    const user = await this.users.findById(userId);
    if (before !== this.forgotten) return this.checkedUser(userId);
    // Oldest first out, so the memory used never grows past the cap.
    this.checked.delete(userId);
    if (this.checked.size >= MAX_CHECKED) this.checked.delete(this.checked.keys().next().value!);
    this.checked.set(userId, { user, until: now + RECHECK_MS });
    return user;
  }
}
