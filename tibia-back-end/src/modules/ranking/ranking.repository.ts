/** One character on the ranking. */
export interface RankedPlayer {
  position: number;
  playerId: number;
  name: string;
  level: number;
  vocation: string | null;
}

export interface LevelRange {
  min: number;
  /** Null for no upper limit. */
  max: number | null;
}

/** Read access to the ranking, worked out from home_player. */
export interface RankingRepository {
  /** Characters in the range, highest level first (then most experience, then oldest). */
  list(range: LevelRange, limit: number, offset: number): Promise<{ items: RankedPlayer[]; total: number }>;
  /** The character's place in the range; null when they are not in it. */
  positionOf(playerId: number, range: LevelRange): Promise<number | null>;
}
