import type { Db } from "../../database/pool.js";
import { PgLedger } from "../wallet/pg-ledger.js";
import { ONCE_PER_ACCOUNT, type GemReason, type GemRepository } from "./gem.repository.js";

export class PgGemRepository extends PgLedger<GemReason> implements GemRepository {
  constructor(db: Db) {
    super(db, {
      currency: "gems",
      select: (lock) => `select a.id as holder, a.coins as balance from home_account a join home_player p on p.account_id = a.id
         where p.id = $1${lock ? " for no key update of a" : ""}`,
      update: "update home_account set coins = $2 where id = $1",
      oncePerAccount: ONCE_PER_ACCOUNT,
    });
  }
}
