import { loadEnv } from "./config/env.js";
import { createPool } from "./database/pool.js";
import { createServices } from "./container.js";
import { PgUnitOfWork } from "./database/unit-of-work.js";
import { pgRepositories } from "./repositories.js";
import { DjangoPasswordHasher } from "./shared/security/django-password.js";
import { buildApp } from "./app.js";
import { paymentsFromEnv } from "./modules/gem-shop/mercado-pago.js";
import { mailerFromEnv } from "./shared/mail/mailer.js";

/** Longest wait for what is under way; hosts kill the process some time after asking it to stop. */
const SHUTDOWN_MS = 20_000;

const env = loadEnv();
const db = createPool(env.DATABASE_URL);
const services = createServices(pgRepositories(db), {
  uow: new PgUnitOfWork(db), hasher: new DjangoPasswordHasher(), mailer: mailerFromEnv(env), payments: paymentsFromEnv(env),
});
const app = await buildApp({ env, db, services });

let stopping = false;
async function shutdown() {
  if (stopping) return;
  stopping = true;
  setTimeout(() => {
    app.log.error("shutdown took too long");
    process.exit(1);
  }, SHUTDOWN_MS).unref();
  try {
    await app.close();
    await db.end();
    process.exit(0);
  } catch (error) {
    app.log.error(error);
    process.exit(1);
  }
}
process.on("SIGINT", shutdown);
process.on("SIGTERM", shutdown);

await app.listen({ port: env.PORT, host: env.HOST });
