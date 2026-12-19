import type { Transaction } from "../../database/unit-of-work.js";

/** Why gold was added or taken; kept with every change in home_gold_ledger. */
export type GoldReason =
  | "from_save" | "stage_run" | "daily" | "npc_buy" | "npc_sale"
  | "market_buy" | "market_refund" | "market_sale"
  | "forge" | "forge_refund" | "enchantment" | "enchantment_refund" | "npc_refund" | "starter" | "raid" | "duel";

export interface GoldChange {
  /** False when nothing changed: a one-time change already happened, or there was too little gold. */
  done: boolean;
  /** True when `ref` was used before for this reason, so the change was skipped. */
  repeated: boolean;
  balance: number;
}

/** A character's gold (home_player.balance, home_gold_ledger). */
export interface GoldRepository {
  balance(playerId: number): Promise<number>;
  /** Adds gold. With a `ref`, the same reason and ref add only once. With `tx`, as part of that transaction. */
  grant(playerId: number, amount: number, reason: GoldReason, ref: string | null, tx?: Transaction): Promise<GoldChange>;
  /** Takes gold if there is enough. With a `ref`, the same reason and ref take only once. With `tx`, as part of that transaction. */
  spend(playerId: number, amount: number, reason: GoldReason, ref: string | null, tx?: Transaction): Promise<GoldChange>;
  /** Whether a change with this reason and ref already happened. */
  has(playerId: number, reason: GoldReason, ref: string): Promise<boolean>;
  /** Gold added for this reason since the given moment. */
  earnedSince(playerId: number, reason: GoldReason, since: Date): Promise<number>;
}
