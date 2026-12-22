import { MemoryLedger } from "../wallet/memory-ledger.js";
import type { DustReason, DustRepository } from "./dust.repository.js";

/** In-memory version for tests. */
export class InMemoryDustRepository extends MemoryLedger<DustReason> implements DustRepository {
  constructor(clock: () => number = Date.now) {
    super((id) => id, clock);
  }
}
