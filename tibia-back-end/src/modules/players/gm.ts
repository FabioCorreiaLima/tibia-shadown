import { EXPERIENCE_RULES } from "../stages/run-experience.js";
import type { Player } from "./player.types.js";

/**
 * Game masters: accounts that test the game, marked in the database with
 * home_account.account_type = 4. Everyone else has 1, the value of a new account.
 */
export const GM_ACCOUNT_TYPE = 4;

/** The level a GM's characters play at: every stage, spell, talent and item opens. */
export const GM_LEVEL = EXPERIENCE_RULES.maxLevel;

/** The character as the game sees it: a GM's is lent the GM's level, and its row keeps the real one. */
export function asPlayed(player: Player): Player {
  return player.isGm ? { ...player, level: Math.max(player.level, GM_LEVEL) } : player;
}
