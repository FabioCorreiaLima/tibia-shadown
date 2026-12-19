import type { Transaction } from "../../database/unit-of-work.js";

/** Why gems were added or taken; kept with every change in game_gem_ledger. */
export type GemReason = "welcome" | "stage_clear" | "first_clear" | "revive" | "daily_task" | "daily_boss" | "forge" | "forge_refund" | "enchantment" | "guild_create" | "guild_refund" | "market_buy" | "market_refund" | "market_sale" | "raid" | "outfit";

export interface GemChange {
  /** False when nothing changed: a one-time change already happened, or there were too few gems. */
  done: boolean;
  /** True when `ref` was used before for this reason, so the change was skipped. */
  repeated: boolean;
  balance: number;
}

/** A character's gems (game_gem_wallet, game_gem_ledger). */
export interface GemRepository {
  balance(playerId: number): Promise<number>;
  /** Adds gems. With a `ref`, the same reason and ref add only once. */
  grant(playerId: number, amount: number, reason: GemReason, ref: string | null, tx?: Transaction): Promise<GemChange>;
  /** Takes gems if there are enough. With a `ref`, the same reason and ref take only once. */
  spend(playerId: number, amount: number, reason: GemReason, ref: string | null, tx?: Transaction): Promise<GemChange>;
  /** Whether a change with this reason and ref already happened. */
  has(playerId: number, reason: GemReason, ref: string): Promise<boolean>;
}
