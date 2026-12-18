import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { DailyTaskService } from "./daily-task.service.js";

const taskParams = idParam.extend({ key: z.string().min(1).max(32).regex(/^[a-z0-9_]+$/) });

export async function dailyTaskRoutes(app: FastifyInstance, opts: { dailyTasks: DailyTaskService }) {
  app.get("/players/:id/daily-tasks", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.dailyTasks.list(currentUser(request).accountId, id);
  });

  app.post("/players/:id/daily-tasks/:key/claim", { preHandler: requireAuth }, async (request) => {
    const { id, key } = taskParams.parse(request.params);
    return opts.dailyTasks.claim(currentUser(request).accountId, id, key);
  });
}
