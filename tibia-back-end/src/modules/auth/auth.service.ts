import type { UnitOfWork } from "../../database/unit-of-work.js";
import { ConflictError, ForbiddenError, UnauthorizedError } from "../../shared/errors.js";
import type { PasswordHasher } from "../../shared/security/django-password.js";
import type { Session, UserRecord } from "./auth.types.js";
import type { UserRepository } from "./user.repository.js";

export interface RegisterInput {
  email: string;
  password: string;
  name: string;
  class_id?: string;
  vocation?: string;
}

/** Login and sign-up rules. Knows nothing about HTTP or SQL. */
export class AuthService {
  constructor(
    private readonly users: UserRepository,
    private readonly hasher: PasswordHasher,
    private readonly uow: UnitOfWork,
    private readonly now: () => Date = () => new Date(),
  ) {}

  async register(input: RegisterInput): Promise<Session> {
    if (await this.users.findByEmail(input.email)) {
      throw new ConflictError("This email already has an account");
    }
    const passwordHash = await this.hasher.hash(input.password);
    const { userId, accountId } = await this.uow.run(async (tx) => {
      const userId = await this.users.createUser({
        email: input.email,
        passwordHash,
        firstName: input.name,
        classId: input.class_id,
        vocation: input.vocation,
      }, tx);
      const accountId = await this.users.createAccount(userId, tx);
      return { userId, accountId };
    });
    return { userId, accountId, email: input.email, name: input.name };
  }

  async login(email: string, password: string): Promise<Session> {
    const user = await this.users.findByEmail(email);
    // Same message for a wrong email and a wrong password, so emails can't be probed.
    if (!user || !(await this.hasher.verify(password, user.passwordHash))) {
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
