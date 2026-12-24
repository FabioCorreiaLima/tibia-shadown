import { createHash } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, emailTaken, ForbiddenError, UnauthorizedError } from "../../shared/errors.js";
import type { PasswordHasher } from "../../shared/security/django-password.js";
import type { Session, UserRecord } from "./auth.types.js";
import type { UserRepository } from "./user.repository.js";

export interface RegisterInput {
  email: string;
  password: string;
  name: string;
}

/** Where a sign-up comes from and how many accounts that network may hold. */
export interface SignUpOrigin {
  address: string;
  mostAccounts: number;
}

/** Extra work that must happen in the same transaction as the new account. */
export type WithNewAccount<T> = (accountId: number) => Promise<T>;

/** What a login token carries. */
export interface SessionClaims {
  sub: string;
  accountId: number;
  /** Changes with the password, so a new password ends every older login. */
  pwd: string;
  /** When the token was signed, in seconds; the JWT library writes it. */
  iat?: number;
}

/** A login that just worked, with what its token has to carry. */
export interface SignedIn {
  session: Session;
  claims: SessionClaims;
}

/** How long a session is trusted before its user is read again; bans and passwords changed on the site take at most this. */
const RECHECK_MS = 30_000;
const MAX_CHECKED = 10_000;

/** Login and sign-up rules. Knows nothing about HTTP or SQL. */
export class AuthService {
  /** Goes up on every `forget`, so a read that began before it is not kept. */
  private forgotten = 0;
  private readonly checked = new Map<number, { user: UserRecord | null; until: number }>();
  /** Compared against when the e-mail has no account, so both answers take the same time. */
  private dummyHash: Promise<string> | null = null;

  constructor(
    private readonly users: UserRepository,
    private readonly hasher: PasswordHasher,
    private readonly uow: UnitOfWork,
    private readonly now: () => Date = () => new Date(),
  ) {}

  register(input: RegisterInput, origin: SignUpOrigin): Promise<SignedIn> {
    return this.registerWith(input, origin);
  }

  /**
   * Creates the login and the game account, and runs `withAccount` (for
   * example the first character) in the same transaction, so a failure
   * leaves nothing half made. A network with its accounts already made gets no
   * other; the ones it has go on playing.
   */
  async registerWith<T>(input: RegisterInput, origin: SignUpOrigin, withAccount?: WithNewAccount<T>): Promise<SignedIn & { extra?: T }> {
    if (await this.users.findByEmail(input.email)) {
      throw emailTaken();
    }
    const passwordHash = await this.hasher.hash(input.password);
    const { userId, accountId, extra } = await this.uow.run(async () => {
      if ((await this.users.holdAndCountOn(origin.address)) >= origin.mostAccounts) {
        throw new AppError("This network already has its accounts", 409, "TOO_MANY_ACCOUNTS");
      }
      const userId = await this.users.createUser({ email: input.email, passwordHash, firstName: input.name });
      await this.users.setLastAddress(userId, origin.address);
      const accountId = await this.users.createAccount(userId);
      const extra = withAccount ? await withAccount(accountId) : undefined;
      return { userId, accountId, extra };
    });
    return { ...signedIn({ userId, accountId, email: input.email, name: input.name }, passwordHash), extra };
  }

  async login(email: string, password: string): Promise<SignedIn> {
    const user = await this.users.findByEmail(email);
    // Same message for a wrong email and a wrong password, so emails can't be probed.
    const passwordHash = user?.passwordHash ?? (await (this.dummyHash ??= this.hasher.hash("no such account")));
    if (!(await this.hasher.verify(password, passwordHash)) || !user) {
      throw new UnauthorizedError("Wrong email or password");
    }
    this.assertCanPlay(user);
    await this.users.touchLastLogin(user.id);
    // Marked with the password that was checked, even if it changed meanwhile.
    return signedIn(this.toSession(user), passwordHash);
  }

  /** Signs in without the password a user whose password is still the marked one. */
  async resume(userId: number, mark: string): Promise<SignedIn> {
    const user = await this.users.findById(userId);
    if (!user || passwordMark(user.passwordHash) !== mark) throw new UnauthorizedError("Sign in again");
    this.assertCanPlay(user);
    await this.users.touchLastLogin(user.id);
    return signedIn(this.toSession(user), user.passwordHash);
  }

  async me(userId: number): Promise<Session> {
    const user = await this.users.findById(userId);
    if (!user) throw new UnauthorizedError("Account no longer exists");
    this.assertCanPlay(user);
    return this.toSession(user);
  }

  /**
   * Throws unless this token's user still exists, may play and has the same
   * password as when it was issued. Keeps the network it is playing from.
   */
  async assertSession(claims: SessionClaims, address: string): Promise<void> {
    const user = await this.checkedUser(Number(claims.sub));
    if (!user || user.accountId !== claims.accountId || passwordMark(user.passwordHash) !== claims.pwd) {
      throw new UnauthorizedError("Sign in again");
    }
    this.assertCanPlay(user);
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
    const now = this.now().getTime();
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

  private assertCanPlay(user: UserRecord): void {
    if (!user.isActive) throw new ForbiddenError("This account is disabled");
    if (user.banUntil && user.banUntil > this.now()) {
      throw new ForbiddenError(`Banned until ${user.banUntil.toISOString()}${user.banReason ? `: ${user.banReason}` : ""}`, "BANNED");
    }
    if (user.accountId === null) throw new ForbiddenError("This login has no game account");
  }

  private toSession(user: UserRecord): Session {
    return { userId: user.id, accountId: user.accountId!, email: user.email, name: user.firstName };
  }
}

function signedIn(session: Session, passwordHash: string): SignedIn {
  return { session, claims: { sub: String(session.userId), accountId: session.accountId, pwd: passwordMark(passwordHash) } };
}

function passwordMark(passwordHash: string): string {
  return createHash("sha256").update(passwordHash).digest("base64url").slice(0, 16);
}
