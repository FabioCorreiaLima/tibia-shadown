import { AppError } from "../../shared/errors.js";

/**
 * The level that opens each thing. The ones where gold or gems go from one
 * character to another keep an account made only to hand over what a new one
 * starts with from paying off at once. The game gets them with the characters.
 */
export const UNLOCK_RULES = {
  /** Selling and buying in the players' market. Taking an offer back is always open. */
  market: 10,
  /** Ranked duels, in the arena or fought by the server. */
  duel: 10,
  /** Founding a guild or asking to join one. Who is already in one stays. */
  guild: 20,
  /** Hunting in a stage while away. Training is open to everyone. */
  offlineHunt: 30,
} as const;

export type Unlock = keyof typeof UNLOCK_RULES;

const CODES: Record<Unlock, string> = {
  market: "MARKET_LEVEL", duel: "DUEL_LEVEL", guild: "GUILD_LEVEL", offlineHunt: "OFFLINE_HUNT_LEVEL",
};

/** Throws while the character's level doesn't open this. */
export function assertUnlocked({ level }: { level: number }, what: Unlock) {
  if (level < UNLOCK_RULES[what]) throw new AppError(`This opens at level ${UNLOCK_RULES[what]}`, 422, CODES[what]);
}
