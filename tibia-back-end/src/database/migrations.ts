import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import type { Database } from "./pool.js";

/** Any number, the same in every server, so only one applies migrations at a time. */
const LOCK_KEY = 8_233_019;

/**
 * Applies the SQL files of `dir` in name order, once each, every file in a
 * transaction of its own. Applied files are recorded in api_schema_migrations.
 * Returns the names applied now.
 */
export async function applyMigrations(db: Database, dir: string, log: (line: string) => void = () => {}): Promise<string[]> {
  // The lock is let go with each transaction; whoever waited reads the list again.
  const locked = <T>(work: () => Promise<T>) => db.transaction(async (client) => {
    await client.query("select pg_advisory_xact_lock($1)", [LOCK_KEY]);
    return work();
  });
  await locked(() => db.query(`create table if not exists api_schema_migrations (
    name text primary key,
    applied_at timestamptz not null default now()
  )`));
  const files = (await readdir(dir)).filter((f) => f.endsWith(".sql")).sort();
  const applied: string[] = [];
  for (const file of files) {
    const sql = await readFile(path.join(dir, file), "utf8");
    const ran = await locked(async () => {
      if ((await db.query("select 1 from api_schema_migrations where name = $1", [file])).rowCount) return false;
      await db.query(sql);
      await db.query("insert into api_schema_migrations (name) values ($1)", [file]);
      return true;
    });
    if (!ran) continue;
    applied.push(file);
    log(`applied ${file}`);
  }
  return applied;
}
