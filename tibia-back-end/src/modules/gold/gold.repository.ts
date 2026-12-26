import type { Ledger } from "../wallet/ledger.js";

/**
 * Why gold was added or taken; kept with every change in home_gold_ledger.
 * Older rows may also have npc_refund, market_refund, forge_refund and
 * enchantment_refund, from when those changes were not one transaction.
 */
export type GoldReason =
  | "from_save" | "stage_run" | "daily_boss" | "daily" | "npc_buy" | "npc_sale"
  | "market_buy" | "market_sale" | "forge" | "enchantment" | "starter" | "raid" | "duel" | "repair"
  | "bank_deposit" | "bank_withdraw" | "chest" | "roulette" | "roulette_prize"
  | "bestiary" | "exchange_buy" | "exchange_sale" | "loot_sale" | "quest";

/** A character's gold (home_player.balance, home_gold_ledger). */
export type GoldRepository = Ledger<GoldReason>;
