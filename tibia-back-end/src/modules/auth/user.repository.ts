import type { Transaction } from "../../database/unit-of-work.js";
import type { NewUser, UserRecord } from "./auth.types.js";

/** Storage contract for logins (home_customuser) and accounts (home_account). */
export interface UserRepository {
  findByEmail(email: string): Promise<UserRecord | null>;
  findById(id: number): Promise<UserRecord | null>;
  /** The e-mail of the login behind a game account. */
  emailOfAccount(accountId: number): Promise<string | null>;
  createUser(user: NewUser, tx: Transaction): Promise<number>;
  createAccount(userId: number, tx: Transaction): Promise<number>;
  touchLastLogin(userId: number): Promise<void>;
  updatePassword(userId: number, passwordHash: string, tx: Transaction): Promise<void>;
}
