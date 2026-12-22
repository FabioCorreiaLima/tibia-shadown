import type { Ledger } from "../wallet/ledger.js";

export type BankReason = "deposit" | "withdraw" | "interest";

/** The gold a character keeps in the bank (home_player.bank_gold, home_gold_ledger with currency "bank"). */
export interface BankRepository extends Ledger<BankReason> {
  /** The last game day (YYYY-MM-DD) whose interest was worked out; null before the first visit. */
  interestDay(playerId: number): Promise<string | null>;
  setInterestDay(playerId: number, day: string): Promise<void>;
}
