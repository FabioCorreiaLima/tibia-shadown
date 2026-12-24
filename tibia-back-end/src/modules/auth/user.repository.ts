import type { NewUser, UserRecord } from "./auth.types.js";

/** Storage contract for logins (home_customuser) and accounts (home_account). */
export interface UserRepository {
  findByEmail(email: string): Promise<UserRecord | null>;
  findById(id: number): Promise<UserRecord | null>;
  createUser(user: NewUser): Promise<number>;
  createAccount(userId: number): Promise<number>;
  setLastAddress(userId: number, address: string): Promise<void>;
  touchLastLogin(userId: number): Promise<void>;
  updatePassword(userId: number, passwordHash: string): Promise<void>;
}
