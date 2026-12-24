/** The answer to a change of a balance. */
export interface LedgerChange {
  /** False when nothing changed: a one-time change already happened, or there was too little. */
  done: boolean;
  /** True when `ref` was used before for this reason, so the change was skipped. */
  repeated: boolean;
  balance: number;
}

/** A balance whose every change is kept in home_gold_ledger: the gold (carried or in the bank) or the dust of a character, or the gems of an account. */
export interface Ledger<Reason extends string> {
  balance(playerId: number): Promise<number>;
  /** Adds. With a `ref`, the same reason and ref add only once. */
  grant(playerId: number, amount: number, reason: Reason, ref: string | null): Promise<LedgerChange>;
  /** Takes if there is enough. With a `ref`, the same reason and ref take only once. */
  spend(playerId: number, amount: number, reason: Reason, ref: string | null): Promise<LedgerChange>;
  /** Whether a change with this reason and ref already happened. */
  has(playerId: number, reason: Reason, ref: string): Promise<boolean>;
  /** How many changes with this reason have a ref that begins like this. */
  count(playerId: number, reason: Reason, refPrefix: string): Promise<number>;
}

/** Adding and taking are the same change with another sign; each kind of storage says how one is made. */
export abstract class BaseLedger<Reason extends string> implements Ledger<Reason> {
  abstract balance(playerId: number): Promise<number>;
  abstract has(playerId: number, reason: Reason, ref: string): Promise<boolean>;
  abstract count(playerId: number, reason: Reason, refPrefix: string): Promise<number>;
  protected abstract change(playerId: number, amount: number, reason: Reason, ref: string | null): Promise<LedgerChange>;

  grant(playerId: number, amount: number, reason: Reason, ref: string | null) {
    return this.change(playerId, Math.abs(amount), reason, ref);
  }

  spend(playerId: number, amount: number, reason: Reason, ref: string | null) {
    return this.change(playerId, -Math.abs(amount), reason, ref);
  }
}
