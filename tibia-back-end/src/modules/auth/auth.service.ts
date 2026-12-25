import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, emailTaken, UnauthorizedError } from "../../shared/errors.js";
import type { PasswordHasher } from "../../shared/security/django-password.js";
import type { Session, UserRecord } from "./auth.types.js";
import { assertCanPlay, passwordMark, signedIn, type SignedIn } from "./session.js";
import type { UserRepository } from "./user.repository.js";

interface RegisterInput {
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
type WithNewAccount<T> = (accountId: number) => Promise<T>;

/** Login and sign-up rules. Knows nothing about HTTP or SQL. */
export class AuthService {
  /** Compared against when the e-mail has no account, so both answers take the same time. */
  private dummyHash: Promise<string> | null = null;

  constructor(
    private readonly users: UserRepository,
    private readonly hasher: PasswordHasher,
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
  ) {}

  /**
   * Creates the login and the game account, and runs `withAccount` (for
   * example the first character) in the same transaction, so a failure
   * leaves nothing half made. A network with its accounts already made gets no
   * other; the ones it has go on playing.
   */
  async register<T>(input: RegisterInput, origin: SignUpOrigin, withAccount?: WithNewAccount<T>): Promise<SignedIn & { extra?: T }> {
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
    assertCanPlay(user, this.now());
    await this.users.touchLastLogin(user.id);
    // Marked with the password that was checked, even if it changed meanwhile.
    return signedIn(this.toSession(user), passwordHash);
  }

  /** Signs in without the password a user whose password is still the marked one. */
  async resume(userId: number, mark: string): Promise<SignedIn> {
    const user = await this.users.findById(userId);
    if (!user || passwordMark(user.passwordHash) !== mark) throw new UnauthorizedError("Sign in again");
    assertCanPlay(user, this.now());
    await this.users.touchLastLogin(user.id);
    return signedIn(this.toSession(user), user.passwordHash);
  }

  async me(userId: number): Promise<Session> {
    const user = await this.users.findById(userId);
    if (!user) throw new UnauthorizedError("Account no longer exists");
    assertCanPlay(user, this.now());
    return this.toSession(user);
  }

  private toSession(user: UserRecord): Session {
    return { userId: user.id, accountId: user.accountId!, email: user.email, name: user.firstName };
  }
}
