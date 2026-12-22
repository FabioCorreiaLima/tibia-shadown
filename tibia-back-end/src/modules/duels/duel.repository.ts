/** One finished ranked duel, kept in home_pvpcombatlog. */
export interface DuelRecord {
  attackerId: number;
  defenderId: number;
  /** 1 when the challenger won, 2 when the challenged character won, null for a draw. */
  winner: 1 | 2 | null;
  at: Date;
  attacker: DuelSideRecord;
  defender: DuelSideRecord;
  turns: number;
  detail: unknown;
}

export interface DuelSideRecord {
  level: number;
  health: number;
  healthLost: number;
  attack: number;
  defense: number;
  totalDamage: number;
  averageDamage: number;
  criticalHits: number;
}

/** One line of a season's duel table. */
export interface DuelStanding {
  playerId: number;
  name: string;
  level: number;
  vocation: string | null;
  wins: number;
  losses: number;
  draws: number;
  points: number;
}

/** A past duel as one character saw it. */
export interface DuelHistoryEntry {
  id: number;
  at: string;
  opponentId: number;
  opponentName: string;
  result: "win" | "loss" | "draw";
}

export interface DuelRepository {
  /** Saves a duel and returns its id. */
  insert(duel: DuelRecord): Promise<number>;
  /** Duels the character fought (on either side) since the moment given. */
  countSince(playerId: number, since: Date): Promise<number>;
  /** Duels between these two characters since the moment given, in either order. */
  countPairSince(a: number, b: number, since: Date): Promise<number>;
  /** The season table: points first, then wins, then fewer losses. */
  standings(from: Date, to: Date, limit: number): Promise<DuelStanding[]>;
  /** One character's line of the season table and its place in it; null when it fought no duel. */
  standingOf(playerId: number, from: Date, to: Date): Promise<{ position: number; standing: DuelStanding } | null>;
  /** The latest duels of one character, newest first. */
  history(playerId: number, limit: number): Promise<DuelHistoryEntry[]>;
}

/** Points for a result in the season table. */
export const DUEL_POINTS = { win: 3, draw: 1, loss: 0 } as const;

/** Puts the season lines in order and keeps the first `limit`. */
export function rankStandings(lines: DuelStanding[], limit: number) {
  return lines
    .sort((a, b) => b.points - a.points || b.wins - a.wins || a.losses - b.losses || a.playerId - b.playerId)
    .slice(0, limit);
}
