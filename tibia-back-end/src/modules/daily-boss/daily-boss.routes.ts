import type { FastifyInstance } from "fastify";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { DailyBossService } from "./daily-boss.service.js";

export async function dailyBossRoutes(app: FastifyInstance, opts: { dailyBoss: DailyBossService }) {
  app.get("/players/:id/daily-boss", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.dailyBoss.today(currentUser(request).accountId, id);
  });
}
