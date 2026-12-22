import type { Db } from "../../database/pool.js";
import { PgLedger } from "../wallet/pg-ledger.js";
import type { GoldReason, GoldRepository } from "./gold.repository.js";

export class PgGoldRepository extends PgLedger<GoldReason> implements GoldRepository {
  constructor(db: Db) {
    super(db, {
      currency: "gold",
      select: (lock) => `select id as holder, balance from home_player where id = $1${lock ? " for no key update" : ""}`,
      update: "update home_player set balance = $2 where id = $1",
    });
  }
}
