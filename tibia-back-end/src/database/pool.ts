import { AsyncLocalStorage } from "node:async_hooks";
import pg from "pg";

// bigint (int8) columns come back as strings by default. Ids, levels and gold
// fit in a JS number, so turn them into numbers and keep a string only if a
// value is too large to be exact.
pg.types.setTypeParser(pg.types.builtins.INT8, (value) => {
  const n = Number(value);
  return Number.isSafeInteger(n) ? n : value;
});
pg.types.setTypeParser(pg.types.builtins.NUMERIC, (value) => Number(value));

/** Something that runs SQL: the database itself or one connection of it. */
export interface Queryable {
  query<R extends pg.QueryResultRow = pg.QueryResultRow>(text: string, values?: unknown[]): Promise<pg.QueryResult<R>>;
}

/** Told about a connection that broke outside any request. */
export type ConnectionErrorHandler = (error: Error) => void;

interface OpenTransaction {
  client: pg.PoolClient;
  /** False once it ended: work left running after it goes back to the pool. */
  open: boolean;
  /** The characters it already holds until it ends. */
  heldPlayers: Set<number>;
}

/**
 * The database. Inside `transaction`, every query of every repository runs on
 * the transaction's own connection by itself, however deep the call is, so a
 * service can join several repositories in one change without passing anything
 * along, and no step can wait for a second connection while holding the first.
 */
export class Database implements Queryable {
  private readonly current = new AsyncLocalStorage<OpenTransaction>();

  constructor(private readonly pool: pg.Pool, private readonly onError: ConnectionErrorHandler = (e) => console.error("database connection lost:", e.message)) {
    // Without a listener, one idle connection dropped by the host would end the process.
    pool.on("error", this.onError);
  }

  query<R extends pg.QueryResultRow = pg.QueryResultRow>(text: string, values?: unknown[]): Promise<pg.QueryResult<R>> {
    const tx = this.current.getStore();
    return (tx?.open ? tx.client : this.pool).query<R>(text, values);
  }

  /** Runs `work` in one transaction and undoes it all if it throws. Inside another one, joins it. */
  async transaction<T>(work: (client: Queryable) => Promise<T>): Promise<T> {
    const outer = this.current.getStore();
    if (outer?.open) return work(outer.client);
    const client = await this.pool.connect();
    const tx: OpenTransaction = { client, open: true, heldPlayers: new Set() };
    let broken: Error | undefined;
    const lost = (error: Error) => {
      broken = error;
      this.onError(error);
    };
    client.on("error", lost);
    try {
      await client.query("BEGIN");
      const result = await this.current.run(tx, () => work(client));
      await client.query("COMMIT");
      return result;
    } catch (error) {
      // Still busy with the query that took too long: closing the connection undoes the change.
      if (timedOut(error)) broken = error;
      // A dead connection can't roll back, and must not hide the first error.
      else await client.query("ROLLBACK").catch((e: Error) => { broken ??= e; });
      throw error;
    } finally {
      tx.open = false;
      client.off("error", lost);
      client.release(broken);
    }
  }

  /**
   * Makes other changes of this character wait until the transaction ends. Every
   * step of a change asks for it, being always the first row locked; only the
   * first one goes to the database.
   */
  async lockPlayer(playerId: number): Promise<void> {
    const tx = this.current.getStore();
    if (tx?.open) {
      if (tx.heldPlayers.has(playerId)) return;
      tx.heldPlayers.add(playerId);
    }
    await this.query("select 1 from home_player where id = $1 for no key update", [playerId]);
  }

  /** Remembers that this transaction already locked the character, with a query of its own. */
  holdsPlayer(playerId: number): void {
    const tx = this.current.getStore();
    if (tx?.open) tx.heldPlayers.add(playerId);
  }

  end(): Promise<void> {
    return this.pool.end();
  }
}

export type Db = Database;

/** The driver gives this error no code. */
const timedOut = (error: unknown): error is Error => error instanceof Error && error.message === "Query read timeout";

/** Longest a query may take, a wait for another change included, before its request fails and the connection is given up. */
export const QUERY_TIMEOUT_MS = 15_000;

/** `queryTimeoutMs` 0 waits as long as it takes, for migrations. */
export function createPool(connectionString: string, { onError, queryTimeoutMs = QUERY_TIMEOUT_MS }: { onError?: ConnectionErrorHandler; queryTimeoutMs?: number } = {}): Database {
  const pool = new pg.Pool({
    connectionString,
    max: 10,
    idleTimeoutMillis: 30_000,
    connectionTimeoutMillis: 10_000,
    query_timeout: queryTimeoutMs,
  });
  // What a migration warns about has to show in the log of the deploy.
  pool.on("connect", (client) => client.on("notice", (n) => {
    if (n.severity === "WARNING") console.warn("database:", n.message);
  }));
  return new Database(pool, onError);
}
