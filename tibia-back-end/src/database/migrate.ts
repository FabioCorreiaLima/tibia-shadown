import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import { loadEnv } from "../config/env.js";
import { createPool, withTransaction } from "./pool.js";

/**
 * Applies the SQL files in /migrations in name order, once each. Applied
 * files are recorded in api_schema_migrations. The files only create new
 * tables; they never change the tables the site already uses.
 */
const MIGRATIONS_DIR = path.resolve(import.meta.dirname, "../../migrations");

const env = loadEnv();
const db = createPool(env.DATABASE_URL);

try {
  await db.query(`create table if not exists api_schema_migrations (
    name text primary key,
    applied_at timestamptz not null default now()
  )`);
  const applied = new Set(
    (await db.query<{ name: string }>("select name from api_schema_migrations")).rows.map((r) => r.name),
  );
  const files = (await readdir(MIGRATIONS_DIR)).filter((f) => f.endsWith(".sql")).sort();
  let count = 0;
  for (const file of files) {
    if (applied.has(file)) continue;
    const sql = await readFile(path.join(MIGRATIONS_DIR, file), "utf8");
    await withTransaction(db, async (client) => {
      await client.query(sql);
      await client.query("insert into api_schema_migrations (name) values ($1)", [file]);
    });
    console.log(`applied ${file}`);
    count++;
  }
  console.log(count === 0 ? "database is up to date" : `${count} migration(s) applied`);
} finally {
  await db.end();
}
