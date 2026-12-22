import { createHash } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { ConflictError, ForbiddenError, UnauthorizedError } from "../../shared/errors.js";
import type { PasswordHasher } from "../../shared/security/django-password.js";
import type { Session, UserRecord } from "./auth.types.js";
import type { UserRepository } from "./user.repository.js";

export interface RegisterInput {
  email: string;
  password: string;
  name: string;
}

/** Extra work that must happen in the same transaction as the new account. */
export type WithNewAccount<T> = (accountId: number) => Promise<T>;

/** What a login token carries. */
export interface SessionClaims {
  sub: string;
  accountId: number;
  /** Changes with the password, so a new password ends every older login. */
  pwd: string;
}

/** How long a session is trusted before its user is read again; bans and passwords changed on the site take at most this. */
const RECHECK_MS = 30_000;
const MAX_CHECKED = 10_000;

/** Login and sign-up rules. Knows nothing about HTTP or SQL. */
export class AuthService {
  private readonly checked = new Map<number, { user: UserRecord | null; until: number }>();
  /** Compared against when the e-mail has no account, so both answers take the same time. */
  private dummyHash: Promise<string> | null = null;

  constructor(
    private readonly users: UserRepository,
    private readonly hasher: PasswordHasher,
    private readonly uow: UnitOfWork,
    private readonly now: () => Date = () => new Date(),
  ) {}

  async register(input: RegisterInput): Promise<Session> {
    return (await this.registerWith(input)).session;
  }

  /**
   * Creates the login and the game account, and runs `withAccount` (for
   * example the first character) in the same transaction, so a failure
   * leaves nothing half made.
   */
  async registerWith<T>(input: RegisterInput, withAccount?: WithNewAccount<T>): Promise<{ session: Session; extra?: T }> {
    if (await this.users.findByEmail(input.email)) {
      throw new ConflictError("This email already has an account");
    }
    const passwordHash = await this.hasher.hash(input.password);
    const { userId, accountId, extra } = await this.uow.run(async () => {
      const userId = await this.users.createUser({ email: input.email, passwordHash, firstName: input.name });
      const accountId = await this.users.createAccount(userId);
      const extra = withAccount ? await withAccount(accountId) : undefined;
      return { userId, accountId, extra };
    });
    return { session: { userId, accountId, email: input.email, name: input.name }, extra };
  }

  async login(email: string, password: string): Promise<Session> {
    const user = await this.users.findByEmail(email);
    // Same message for a wrong email and a wrong password, so emails can't be probed.
    const passwordHash = user?.passwordHash ?? (await (this.dummyHash ??= this.hasher.hash("no such account")));
    if (!(await this.hasher.verify(password, passwordHash)) || !user) {
      throw new UnauthorizedError("Wrong email or password");
    }
    this.assertCanPlay(user);
    await this.users.touchLastLogin(user.id);
    return this.toSession(user);
  }

  async me(userId: number): Promise<Session> {
    const user = await this.users.findById(userId);
    if (!user) throw new UnauthorizedError("Account no longer exists");
    this.assertCanPlay(user);
    return this.toSession(user);
  }

  /** What the token of this session has to carry. */
  async claims(session: Session): Promise<SessionClaims> {
    this.forget(session.userId);
    const user = await this.checkedUser(session.userId);
    if (!user) throw new UnauthorizedError("Account no longer exists");
    return { sub: String(session.userId), accountId: session.accountId, pwd: passwordMark(user.passwordHash) };
  }

  /** Throws unless this token's user still exists, may play and has the same password as when it was issued. */
  async assertSession(claims: SessionClaims): Promise<void> {
    const user = await this.checkedUser(Number(claims.sub));
    if (!user || user.accountId !== claims.accountId || passwordMark(user.passwordHash) !== claims.pwd) {
      throw new UnauthorizedError("Sign in again");
    }
    this.assertCanPlay(user);
  }

  /** Reads this user again on the next request, after a change made here. */
  forget(userId: number) {
    this.checked.delete(userId);
  }

  private async checkedUser(userId: number) {
    const now = this.now().getTime();
    const known = this.checked.get(userId);
    if (known && known.until > now) return known.user;
    const user = await this.users.findById(userId);
    // Oldest first out, so the memory used never grows past the cap.
    this.checked.delete(userId);
    if (this.checked.size >= MAX_CHECKED) this.checked.delete(this.checked.keys().next().value!);
    this.checked.set(userId, { user, until: now + RECHECK_MS });
    return user;
  }

  private assertCanPlay(user: UserRecord): void {
    if (!user.isActive) throw new ForbiddenError("This account is disabled");
    if (user.banUntil && user.banUntil > this.now()) {
      throw new ForbiddenError(`Banned until ${user.banUntil.toISOString()}${user.banReason ? `: ${user.banReason}` : ""}`);
    }
    if (user.accountId === null) throw new ForbiddenError("This login has no game account");
  }

  private toSession(user: UserRecord): Session {
    return { userId: user.id, accountId: user.accountId!, email: user.email, name: user.firstName };
  }
}

function passwordMark(passwordHash: string): string {
  return createHash("sha256").update(passwordHash).digest("base64url").slice(0, 16);
}
