import type { Ledger } from "../wallet/ledger.js";

/**
 * Why gems were added or taken; kept with every change in home_gold_ledger
 * (currency "gems"). Older rows may also have stage_clear, first_clear, daily_boss, forge, forge_refund, enchantment,
 * guild_refund and market_refund.
 */
export type GemReason =
  | "welcome" | "revive" | "daily_task"
  | "guild_create" | "market_buy" | "market_sale" | "raid" | "outfit" | "roulette"
  | "vip" | "exchange_offer" | "exchange_back" | "exchange_buy"
  | "purchase" | "purchase_back";

/** Given once to the whole account, whichever character asks first. The others count for each character. */
export const ONCE_PER_ACCOUNT: ReadonlySet<GemReason> = new Set<GemReason>(["welcome"]);

/**
 * The gems: one balance per account (home_account.coins), shared by its
 * characters. Every change is kept with the character that made it.
 */
export type GemRepository = Ledger<GemReason>;
