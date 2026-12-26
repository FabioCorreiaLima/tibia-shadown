import type { Ledger } from "../wallet/ledger.js";

/**
 * Why gems were added or taken; kept with every change in home_gold_ledger
 * (currency "gems"). Older rows may also have forge, forge_refund, enchantment,
 * guild_refund and market_refund.
 */
export type GemReason =
  | "welcome" | "stage_clear" | "first_clear" | "revive" | "daily_task" | "daily_boss"
  | "guild_create" | "market_buy" | "market_sale" | "raid" | "outfit" | "roulette"
  | "bestiary" | "vip" | "exchange_offer" | "exchange_back" | "exchange_buy";

/** Given once to the whole account, whichever character asks first. The others count for each character. */
export const ONCE_PER_ACCOUNT: ReadonlySet<GemReason> = new Set<GemReason>(["welcome"]);

/**
 * The gems: one balance per account (home_account.coins), shared by its
 * characters. Every change is kept with the character that made it.
 */
export type GemRepository = Ledger<GemReason>;
