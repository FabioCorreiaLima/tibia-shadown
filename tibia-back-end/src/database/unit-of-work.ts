import type pg from "pg";
import type { Db } from "./pool.js";
import { withTransaction } from "./pool.js";

/** Opaque handle passed to repositories so they share one connection. */
export type Transaction = pg.PoolClient | null;

/**
 * Lets a service run several repository calls in one transaction without
 * knowing about SQL. The pg version opens a transaction; the in-memory ones
 * used by tests just run the work (Noop) or undo it on failure (Memory).
 */
export interface UnitOfWork {
  run<T>(work: (tx: Transaction) => Promise<T>): Promise<T>;
}

/**
 * Runs `work` on the caller's transaction when there is one, or in a
 * transaction of its own. Repositories use it so the same method works alone
 * or as one step of a bigger change.
 */
export function inTransaction<T>(db: Db, tx: Transaction | undefined, work: (client: pg.PoolClient) => Promise<T>): Promise<T> {
  return tx ? work(tx) : withTransaction(db, work);
}

/** Postgres gave up one of two transactions waiting on each other; running it again is safe. */
const RETRYABLE = new Set(["40P01", "40001"]);
const ATTEMPTS = 3;

export class PgUnitOfWork implements UnitOfWork {
  constructor(private readonly db: Db) {}
  async run<T>(work: (tx: Transaction) => Promise<T>): Promise<T> {
    for (let attempt = 1; ; attempt++) {
      try {
        return await withTransaction(this.db, (client) => work(client));
      } catch (error) {
        const code = (error as { code?: string } | null)?.code;
        if (attempt >= ATTEMPTS || !code || !RETRYABLE.has(code)) throw error;
      }
    }
  }
}

export class NoopUnitOfWork implements UnitOfWork {
  run<T>(work: (tx: Transaction) => Promise<T>): Promise<T> {
    return work(null);
  }
}

/** An in-memory store that can be put back as it was (see MemoryUnitOfWork). */
export interface Snapshottable {
  /** Copies the current state; calling the returned function restores it. */
  snapshot(): () => void;
}

/**
 * Tests' stand-in for a database transaction: one unit of work at a time (as
 * row locks would make them wait) and, if the work throws, every store goes
 * back to how it was before it started.
 */
export class MemoryUnitOfWork implements UnitOfWork {
  private queue: Promise<unknown> = Promise.resolve();

  constructor(private readonly stores: Snapshottable[]) {}

  run<T>(work: (tx: Transaction) => Promise<T>): Promise<T> {
    const next = this.queue.then(async () => {
      const restores = this.stores.map((s) => s.snapshot());
      try {
        return await work(null);
      } catch (error) {
        for (const restore of restores) restore();
        throw error;
      }
    });
    this.queue = next.catch(() => undefined);
    return next;
  }
}
