import { MemoryLedger } from "../wallet/memory-ledger.js";
import { ONCE_PER_ACCOUNT, type GemReason, type GemRepository } from "./gem.repository.js";

/** In-memory version for tests. `accountOf` says whose wallet a character uses. */
export class InMemoryGemRepository extends MemoryLedger<GemReason> implements GemRepository {
  constructor(accountOf: (playerId: number) => number = (id) => id) {
    super(accountOf, Date.now, ONCE_PER_ACCOUNT);
  }
}
