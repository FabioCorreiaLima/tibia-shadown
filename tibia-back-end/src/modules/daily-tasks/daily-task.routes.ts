import type { FastifyInstance } from "fastify";
import { keyInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { DailyTaskService } from "./daily-task.service.js";

export async function dailyTaskRoutes(app: FastifyInstance, opts: { dailyTasks: DailyTaskService }) {
  app.get("/players/:id/daily-tasks", { preHandler: requireAuth }, async (request) =>
    opts.dailyTasks.list(...ownCharacter(request)));

  app.post("/players/:id/daily-tasks/:key/claim", { preHandler: requireAuth }, async (request) =>
    opts.dailyTasks.claim(...ownCharacter(request), keyInAddress(request, "key")));
}
