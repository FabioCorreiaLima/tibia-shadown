import { AsyncLocalStorage } from "node:async_hooks";
import { setTimeout } from "node:timers/promises";
import type { Database } from "./pool.js";

/**
 * Lets a service join several repository calls in one change: all of it
 * happens or none. A `run` inside another one is part of the outer change.
 */
export interface UnitOfWork {
  run<T>(work: () => Promise<T>): Promise<T>;
  /** Runs this once the change under way is saved, or never if it is undone; right now outside of one. For telling others about it. */
  afterwards(tell: () => void): void;
}

/** What waits for the change that is running, in the order it was asked. */
class Afterwards {
  private readonly running = new AsyncLocalStorage<(() => void)[]>();

  get active() {
    return this.running.getStore() !== undefined;
  }

  add(tell: () => void) {
    const waiting = this.running.getStore();
    if (waiting) waiting.push(tell);
    else tell();
  }

  /** Runs `work` as the outermost change and, once it is saved, tells what waited for it. */
  async around<T>(work: () => Promise<T>): Promise<T> {
    const waiting: (() => void)[] = [];
    const result = await this.running.run(waiting, work);
    for (const tell of waiting) tell();
    return result;
  }
}

/** Postgres gave up one of two transactions waiting on each other; running it again is safe. */
const RETRYABLE = new Set(["40P01", "40001"]);
const ATTEMPTS = 3;

export class PgUnitOfWork implements UnitOfWork {
  private readonly after = new Afterwards();

  constructor(private readonly db: Database) {}

  afterwards(tell: () => void) {
    this.after.add(tell);
  }

  async run<T>(work: () => Promise<T>): Promise<T> {
    // Only the outermost one can start over; a step alone would lose the steps before it.
    if (this.after.active) return this.db.transaction(work);
    for (let attempt = 1; ; attempt++) {
      try {
        return await this.after.around(() => this.db.transaction(work));
      } catch (error) {
        const code = (error as { code?: string } | null)?.code;
        if (attempt >= ATTEMPTS || !code || !RETRYABLE.has(code)) throw error;
        // A different wait for each, or the same ones would meet again at once.
        await setTimeout(attempt * (10 + Math.random() * 40));
      }
    }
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
  private readonly after = new Afterwards();

  constructor(private readonly stores: Snapshottable[] = []) {}

  afterwards(tell: () => void) {
    this.after.add(tell);
  }

  run<T>(work: () => Promise<T>): Promise<T> {
    if (this.after.active) return work();
    const next = this.queue.then(async () => {
      const restores = this.stores.map((s) => s.snapshot());
      try {
        return await this.after.around(work);
      } catch (error) {
        for (const restore of restores) restore();
        throw error;
      }
    });
    this.queue = next.catch(() => undefined);
    return next;
  }
}
