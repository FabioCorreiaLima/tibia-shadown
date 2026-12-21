import type { FastifyInstance } from "fastify";
import type { Db } from "../../database/pool.js";

export async function healthRoutes(app: FastifyInstance, opts: { db?: Db }) {
  app.get("/health", async () => {
    let database = "skipped";
    if (opts.db) {
      await opts.db.query("select 1");
      database = "ok";
    }
    // Which commit is running (Render sets this), so the deploy can be checked.
    return { status: "ok", database, commit: process.env.RENDER_GIT_COMMIT ?? null };
  });
}
