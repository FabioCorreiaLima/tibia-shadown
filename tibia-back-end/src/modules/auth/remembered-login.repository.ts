/** One device that stays signed in ("Continuar conectado"), kept in home_remembered_login. */
export interface RememberedLogin {
  userId: number;
  /** Of the token the device keeps; the token itself is never stored. */
  tokenHash: string;
  /** Mark of the password the device signed in with; a new password ends it. */
  passwordMark: string;
  expiresAt: Date;
}

export interface RememberedLoginRepository {
  /** Saves a device and keeps only the latest `max` of its user, none expired. */
  add(login: RememberedLogin, now: Date, max: number): Promise<void>;
  /** The device of this token, now good until `expiresAt`; null when there is none or it expired. */
  use(tokenHash: string, now: Date, expiresAt: Date): Promise<RememberedLogin | null>;
  remove(tokenHash: string): Promise<void>;
}
