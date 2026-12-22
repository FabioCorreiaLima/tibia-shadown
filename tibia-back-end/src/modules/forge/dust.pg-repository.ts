import type { Db } from "../../database/pool.js";
import { PgLedger } from "../wallet/pg-ledger.js";
import type { DustReason, DustRepository } from "./dust.repository.js";

export class PgDustRepository extends PgLedger<DustReason> implements DustRepository {
  constructor(db: Db) {
    super(db, {
      currency: "dust",
      select: (lock) => `select id as holder, coalesce(dust, 0) as balance from home_player where id = $1${lock ? " for no key update" : ""}`,
      update: "update home_player set dust = $2 where id = $1",
    });
  }
}
