import { snapshotOf } from "../../database/snapshot.js";
import { MemoryLedger } from "../wallet/memory-ledger.js";
import type { BankReason, BankRepository } from "./bank.repository.js";

/** In-memory version for tests. */
export class InMemoryBankRepository extends MemoryLedger<BankReason> implements BankRepository {
  private readonly days = new Map<number, string>();

  constructor(clock: () => number = Date.now) {
    super((id) => id, clock);
  }

  override snapshot() {
    return snapshotOf(this.wallets, this.ledger, this.days);
  }

  async interestDay(playerId: number) {
    return this.days.get(playerId) ?? null;
  }

  async setInterestDay(playerId: number, day: string) {
    this.days.set(playerId, day);
  }
}
