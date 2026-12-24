/** A login row: one home_customuser joined with its home_account. */
export interface UserRecord {
  id: number;
  email: string;
  passwordHash: string;
  firstName: string;
  isActive: boolean;
  banUntil: Date | null;
  banReason: string | null;
  accountId: number | null;
  isGm: boolean;
  /** The network the account last played from (networkOf). */
  lastAddress: string | null;
}

export interface NewUser {
  email: string;
  passwordHash: string;
  firstName: string;
}

export interface Session {
  userId: number;
  accountId: number;
  email: string;
  name: string;
}
