/** A kind of monster the bestiary counts. */
export interface BestiaryMonster {
  key: string;
  name: string;
  /** Level of the first stage it lives in. */
  level: number;
}

/** How one kind of monster is going for a character. */
export interface MonsterKills {
  key: string;
  kills: number;
  /** Steps whose prize was already taken. */
  claimed: number;
}

/** The kills of each character by kind of monster (home_monster_kills). */
export interface BestiaryRepository {
  /** Every common monster that lives in an open stage, the first stages first. */
  monsters(): Promise<BestiaryMonster[]>;
  kills(playerId: number): Promise<MonsterKills[]>;
  /** Adds to the kinds beaten and says how many of each there are now. */
  add(playerId: number, kills: ReadonlyMap<string, number>): Promise<MonsterKills[]>;
  /** Marks the prizes up to `claimed` as taken; false when they already were. */
  claim(playerId: number, key: string, claimed: number): Promise<boolean>;
}
