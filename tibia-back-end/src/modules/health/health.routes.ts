import type { FastifyInstance } from "fastify";
import type { Db } from "../../database/pool.js";

export async function healthRoutes(app: FastifyInstance, opts: { db?: Db }) {
  // The host asks this every few seconds, so it leaves the database alone: asking
  // would keep it from ever resting, and a database that is out would have the
  // server restarted, which fixes nothing and disconnects everyone.
  // The commit is the one running (Render sets it), so a deploy can be checked.
  app.get("/health", async () => ({ status: "ok", commit: process.env.RENDER_GIT_COMMIT ?? null }));

  app.get("/health/database", async (request, reply) => {
    if (!opts.db) return { database: "skipped" };
    try {
      await opts.db.query("select 1");
      return { database: "ok" };
    } catch (error) {
      request.log.error(error);
      return reply.status(503).send({ database: "down" });
    }
  });
}
