import type { NewUser, UserRecord } from "./auth.types.js";

/** Storage contract for logins (home_customuser) and accounts (home_account). */
export interface UserRepository {
  findByEmail(email: string): Promise<UserRecord | null>;
  findById(id: number): Promise<UserRecord | null>;
  createUser(user: NewUser): Promise<number>;
  createAccount(userId: number): Promise<number>;
  /** How many accounts were last on this network. Holds it until the transaction ends, so two sign-ups at once count each other. */
  holdAndCountOn(address: string): Promise<number>;
  setLastAddress(userId: number, address: string): Promise<void>;
  touchLastLogin(userId: number): Promise<void>;
  updatePassword(userId: number, passwordHash: string): Promise<void>;
}
