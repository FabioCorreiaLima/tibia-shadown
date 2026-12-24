import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { NewUser, UserRecord } from "./auth.types.js";
import type { UserRepository } from "./user.repository.js";

/** In-memory version for tests and for running without a database. */
export class InMemoryUserRepository implements UserRepository, Snapshottable {
  readonly users: UserRecord[] = [];
  /** The networks closed with a ban, by user. */
  readonly closedAddresses = new Map<number, { address: string | null; until: Date | null }>();
  private nextUserId = 1;
  private nextAccountId = 1;

  snapshot() {
    return snapshotOf(this.users);
  }

  async findByEmail(email: string): Promise<UserRecord | null> {
    return this.users.find((u) => u.email.toLowerCase() === email.toLowerCase()) ?? null;
  }

  async findById(id: number): Promise<UserRecord | null> {
    return this.users.find((u) => u.id === id) ?? null;
  }

  async createUser(user: NewUser): Promise<number> {
    const id = this.nextUserId++;
    this.users.push({ id, ...user, isActive: true, banUntil: null, banReason: null, accountId: null, isGm: false, lastAddress: null });
    return id;
  }

  async createAccount(userId: number): Promise<number> {
    const user = this.users.find((u) => u.id === userId);
    if (!user) throw new Error(`user ${userId} missing`);
    user.accountId = this.nextAccountId++;
    return user.accountId;
  }

  async holdAndCountOn(address: string): Promise<number> {
    return this.users.filter((u) => u.lastAddress === address).length;
  }

  async setLastAddress(userId: number, address: string): Promise<void> {
    const user = this.users.find((u) => u.id === userId);
    if (user) user.lastAddress = address;
  }

  async touchLastLogin(): Promise<void> {}

  async updatePassword(userId: number, passwordHash: string): Promise<void> {
    const user = this.users.find((u) => u.id === userId);
    if (user) user.passwordHash = passwordHash;
  }
}
