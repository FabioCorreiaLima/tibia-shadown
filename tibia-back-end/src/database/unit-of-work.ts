import type pg from "pg";
import type { Db } from "./pool.js";
import { withTransaction } from "./pool.js";

/** Opaque handle passed to repositories so they share one connection. */
export type Transaction = pg.PoolClient | null;

/**
 * Lets a service run several repository calls in one transaction without
 * knowing about SQL. The pg version opens a transaction; the in-memory one
 * used by tests just runs the work.
 */
export interface UnitOfWork {
  run<T>(work: (tx: Transaction) => Promise<T>): Promise<T>;
}

export class PgUnitOfWork implements UnitOfWork {
  constructor(private readonly db: Db) {}
  run<T>(work: (tx: Transaction) => Promise<T>): Promise<T> {
    return withTransaction(this.db, (client) => work(client));
  }
}

export class NoopUnitOfWork implements UnitOfWork {
  run<T>(work: (tx: Transaction) => Promise<T>): Promise<T> {
    return work(null);
  }
}
