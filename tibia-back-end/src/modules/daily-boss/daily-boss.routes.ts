import type { FastifyInstance } from "fastify";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { DailyBossService } from "./daily-boss.service.js";

export async function dailyBossRoutes(app: FastifyInstance, opts: { dailyBoss: DailyBossService }) {
  app.get("/players/:id/daily-boss", { preHandler: requireAuth }, async (request) =>
    opts.dailyBoss.today(...ownCharacter(request)));
}
