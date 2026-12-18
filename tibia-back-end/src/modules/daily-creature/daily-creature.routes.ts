import type { FastifyInstance } from "fastify";
import type { DailyCreatureService } from "./daily-creature.service.js";

export async function dailyCreatureRoutes(app: FastifyInstance, opts: { dailyCreature: DailyCreatureService }) {
  app.get("/daily-creature", async () => opts.dailyCreature.today());
}
