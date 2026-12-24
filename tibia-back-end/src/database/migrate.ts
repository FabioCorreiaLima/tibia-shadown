import path from "node:path";
import { loadEnv } from "../config/env.js";
import { applyMigrations } from "./migrations.js";
import { createPool } from "./pool.js";

/** Command line: brings the database of DATABASE_URL up to date with /migrations. */
const db = createPool(loadEnv().DATABASE_URL, { queryTimeoutMs: 0 });
try {
  const applied = await applyMigrations(db, path.resolve(import.meta.dirname, "../../migrations"), console.log);
  console.log(applied.length === 0 ? "database is up to date" : `${applied.length} migration(s) applied`);
} finally {
  await db.end();
}
