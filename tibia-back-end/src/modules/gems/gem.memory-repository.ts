import type { Snapshottable } from "../../database/unit-of-work.js";
import type { GemChange, GemReason, GemRepository } from "./gem.repository.js";

/** In-memory version for tests. */
export class InMemoryGemRepository implements GemRepository, Snapshottable {
  readonly wallets = new Map<number, number>();
  readonly ledger: { playerId: number; amount: number; reason: GemReason; ref: string | null }[] = [];

  snapshot() {
    const wallets = new Map(this.wallets);
    const size = this.ledger.length;
    return () => {
      this.wallets.clear();
      for (const [k, v] of wallets) this.wallets.set(k, v);
      this.ledger.length = size;
    };
  }

  async balance(playerId: number): Promise<number> {
    return this.wallets.get(playerId) ?? 0;
  }

  grant(playerId: number, amount: number, reason: GemReason, ref: string | null): Promise<GemChange> {
    return this.change(playerId, Math.abs(amount), reason, ref);
  }

  spend(playerId: number, amount: number, reason: GemReason, ref: string | null): Promise<GemChange> {
    return this.change(playerId, -Math.abs(amount), reason, ref);
  }

  async has(playerId: number, reason: GemReason, ref: string): Promise<boolean> {
    return this.ledger.some((l) => l.playerId === playerId && l.reason === reason && l.ref === ref);
  }

  private async change(playerId: number, amount: number, reason: GemReason, ref: string | null): Promise<GemChange> {
    const balance = this.wallets.get(playerId) ?? 0;
    if (ref !== null && this.ledger.some((l) => l.playerId === playerId && l.reason === reason && l.ref === ref)) {
      return { done: false, repeated: true, balance };
    }
    const next = balance + amount;
    if (next < 0) return { done: false, repeated: false, balance };
    this.wallets.set(playerId, next);
    this.ledger.push({ playerId, amount, reason, ref });
    return { done: true, repeated: false, balance: next };
  }
}
