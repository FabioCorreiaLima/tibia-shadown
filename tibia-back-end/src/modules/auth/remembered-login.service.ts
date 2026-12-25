import { createHash, randomBytes } from "node:crypto";
import { UnauthorizedError } from "../../shared/errors.js";
import type { AuthService } from "./auth.service.js";
import type { SessionClaims, SignedIn } from "./session.js";
import type { RememberedLoginRepository } from "./remembered-login.repository.js";
import { DAY_MS } from "../../shared/game-day.js";

export const REMEMBER_RULES = {
  /** Counted from the last time the device came back. */
  days: 30,
  /** The oldest one signs out when another comes in. */
  maxDevices: 5,
} as const;

const hashOf = (token: string) => createHash("sha256").update(token).digest("hex");

/**
 * "Continuar conectado": the device keeps a long random token that it trades
 * for a normal 24-hour session when the game opens. It opens nothing by itself,
 * and the database only has its hash, so reading the table lets nobody in.
 */
export class RememberedLoginService {
  constructor(
    private readonly logins: RememberedLoginRepository,
    private readonly auth: AuthService,
    private readonly now: () => number = Date.now,
  ) {}

  /** Remembers the device that just signed in; returns the token it has to keep. */
  async remember(claims: SessionClaims): Promise<string> {
    const token = randomBytes(32).toString("base64url");
    await this.logins.add({
      userId: Number(claims.sub), tokenHash: hashOf(token), passwordMark: claims.pwd, expiresAt: this.expiry(),
    }, new Date(this.now()), REMEMBER_RULES.maxDevices);
    return token;
  }

  /** Signs the device in again. A banned account is refused but its device is kept, for when the ban ends. */
  async resume(token: string): Promise<SignedIn> {
    const login = await this.logins.use(hashOf(token), new Date(this.now()), this.expiry());
    if (!login) throw new UnauthorizedError("Sign in again");
    try {
      return await this.auth.resume(login.userId, login.passwordMark);
    } catch (error) {
      if (error instanceof UnauthorizedError) await this.logins.remove(login.tokenHash);
      throw error;
    }
  }

  forget(token: string): Promise<void> {
    return this.logins.remove(hashOf(token));
  }

  private expiry() {
    return new Date(this.now() + REMEMBER_RULES.days * DAY_MS);
  }
}
