import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { StageService } from "./stage.service.js";

const stageId = z.string().trim().min(1).max(64).regex(/^[a-z0-9_]+$/);
const runBody = z.object({
  cleared: z.boolean(),
  timeSeconds: z.number().int().min(0).max(24 * 3600),
  score: z.number().int().min(0).default(0),
  kills: z.number().int().min(0).max(100_000).default(0),
  experienceGained: z.number().int().min(0).default(0),
  goldGained: z.number().int().min(0).default(0),
});

export async function stageRoutes(app: FastifyInstance, opts: { stages: StageService }) {
  app.get("/stages", async () => ({ items: await opts.stages.list() }));

  app.get("/stages/:stageId/leaderboard", async (request) => {
    const { stageId: id } = z.object({ stageId }).parse(request.params);
    return { items: await opts.stages.leaderboard(id) };
  });

  app.get("/players/:id/stages", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return { items: await opts.stages.progress(currentUser(request).accountId, id) };
  });

  app.post("/players/:id/stages/:stageId/runs", { preHandler: requireAuth }, async (request, reply) => {
    const params = idParam.extend({ stageId }).parse(request.params);
    const body = runBody.parse(request.body);
    const progress = await opts.stages.recordRun(currentUser(request).accountId, params.id, params.stageId, body);
    return reply.status(201).send(progress);
  });
}
