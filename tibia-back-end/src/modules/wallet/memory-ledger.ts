import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import { BaseLedger, type LedgerChange } from "./ledger.js";

/** In-memory ledger for tests. `holderOf` says whose balance a character uses. */
export class MemoryLedger<Reason extends string> extends BaseLedger<Reason> implements Snapshottable {
  readonly wallets = new Map<number, number>();
  readonly ledger: { playerId: number; amount: number; reason: Reason; ref: string | null; at: number }[] = [];

  constructor(
    private readonly holderOf: (playerId: number) => number,
    private readonly clock: () => number,
    private readonly oncePerAccount: ReadonlySet<Reason> = new Set(),
  ) {
    super();
  }

  snapshot() {
    return snapshotOf(this.wallets, this.ledger);
  }

  async balance(playerId: number): Promise<number> {
    return this.wallets.get(this.holderOf(playerId)) ?? 0;
  }

  async has(playerId: number, reason: Reason, ref: string): Promise<boolean> {
    const same = (other: number) => this.oncePerAccount.has(reason) ? this.holderOf(other) === this.holderOf(playerId) : other === playerId;
    return this.ledger.some((l) => same(l.playerId) && l.reason === reason && l.ref === ref);
  }

  async count(playerId: number, reason: Reason, refPrefix: string): Promise<number> {
    return this.ledger.filter((l) => l.playerId === playerId && l.reason === reason && l.ref?.startsWith(refPrefix)).length;
  }

  protected async change(playerId: number, amount: number, reason: Reason, ref: string | null): Promise<LedgerChange> {
    const holder = this.holderOf(playerId);
    const balance = this.wallets.get(holder) ?? 0;
    if (ref !== null && await this.has(playerId, reason, ref)) return { done: false, repeated: true, balance };
    const next = balance + amount;
    if (next < 0) return { done: false, repeated: false, balance };
    this.wallets.set(holder, next);
    this.ledger.push({ playerId, amount, reason, ref, at: this.clock() });
    return { done: true, repeated: false, balance: next };
  }
}
