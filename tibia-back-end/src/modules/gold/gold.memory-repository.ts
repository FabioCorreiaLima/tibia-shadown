import { MemoryLedger } from "../wallet/memory-ledger.js";
import type { GoldReason, GoldRepository } from "./gold.repository.js";

/** In-memory version for tests. */
export class InMemoryGoldRepository extends MemoryLedger<GoldReason> implements GoldRepository {
  constructor(clock: () => number = Date.now) {
    super((id) => id, clock);
  }
}
