/** The account behind a character's name. */
export interface BanTarget {
  userId: number;
  accountId: number;
  characterName: string;
  isGm: boolean;
  /** The network it last played from; null when it hasn't since these are kept. */
  lastAddress: string | null;
}

export interface NewBan {
  until: Date;
  reason: string;
  /** The network closed with the account, and until when. */
  address: string | null;
  addressUntil: Date | null;
}

export interface ActiveBan {
  userId: number;
  characters: string[];
  until: Date;
  reason: string | null;
  addressUntil: Date | null;
}

/** Storage contract for the bans, kept in home_customuser. */
export interface BanRepository {
  findTarget(characterName: string): Promise<BanTarget | null>;
  ban(userId: number, ban: NewBan): Promise<void>;
  /** False when the account wasn't banned. */
  lift(userId: number): Promise<boolean>;
  listActive(now: Date): Promise<ActiveBan[]>;
  closedAddresses(now: Date): Promise<string[]>;
}
