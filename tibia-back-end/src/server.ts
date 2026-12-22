import { loadEnv } from "./config/env.js";
import { createPool } from "./database/pool.js";
import { createServices } from "./container.js";
import { buildApp } from "./app.js";
import { mailerFromEnv } from "./shared/mail/mailer.js";

const env = loadEnv();
const db = createPool(env.DATABASE_URL);
const app = await buildApp({ env, db, services: createServices(db, mailerFromEnv(env), env.GM_EMAILS) });

const shutdown = async () => {
  await app.close();
  await db.end();
  process.exit(0);
};
process.on("SIGINT", shutdown);
process.on("SIGTERM", shutdown);

await app.listen({ port: env.PORT, host: env.HOST });
