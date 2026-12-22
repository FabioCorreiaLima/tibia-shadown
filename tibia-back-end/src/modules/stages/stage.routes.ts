import type { FastifyInstance } from "fastify";
import { publicFor } from "../../shared/http/cache.js";
import { z } from "zod";
import { currentUser, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { StageService } from "./stage.service.js";

const stageId = z.string().trim().min(1).max(64).regex(/^[a-z0-9_]+$/);
// Only how the run ended comes from the game. Time, score, experience and gold
// are worked out on the server, so a changed client can't fake them.
const runBody = z.object({
  runId: z.string().uuid(),
  cleared: z.boolean(),
  kills: z.number().int().min(0).max(100_000).default(0),
});

const startBody = z.object({ danger: z.number().int().min(0).max(20).default(0) });

export async function stageRoutes(app: FastifyInstance, opts: { stages: StageService }) {
  app.get("/stages", { preHandler: publicFor(60) }, async () => ({ items: await opts.stages.list() }));

  app.get("/stages/drops", { preHandler: publicFor(300) }, async () => ({ stages: await opts.stages.drops() }));

  app.get("/stages/:stageId/info", { preHandler: publicFor(60) }, async (request) => {
    const { stageId: id } = z.object({ stageId }).parse(request.params);
    return opts.stages.info(id);
  });

  app.get("/stages/:stageId/leaderboard", async (request) => {
    const { stageId: id } = z.object({ stageId }).parse(request.params);
    return { items: await opts.stages.leaderboard(id) };
  });

  app.get("/players/:id/stages", { preHandler: requireAuth }, async (request) =>
    ({ items: await opts.stages.progress(...ownCharacter(request)) }));

  app.get("/players/:id/stages/danger", { preHandler: requireAuth }, async (request) =>
    opts.stages.dangerLevels(...ownCharacter(request)));

  app.post("/players/:id/stages/:stageId/start", { preHandler: requireAuth }, async (request, reply) => {
    const params = idParam.extend({ stageId }).parse(request.params);
    const { danger } = startBody.parse(request.body ?? {});
    const run = await opts.stages.startRun(currentUser(request).accountId, params.id, params.stageId, danger);
    return reply.status(201).send(run);
  });

  app.post("/players/:id/stages/:stageId/runs", { preHandler: requireAuth }, async (request, reply) => {
    const params = idParam.extend({ stageId }).parse(request.params);
    const body = runBody.parse(request.body);
    const { result, progress, ...earned } = await opts.stages.finishRun(
      currentUser(request).accountId, params.id, params.stageId, body.runId, body.cleared, body.kills);
    return reply.status(201).send({ ...progress, run: result, ...earned });
  });

  // Getting back up after falling costs gems; the server checks the run and the balance.
  app.post("/players/:id/stages/:stageId/revive", { preHandler: requireAuth }, async (request) => {
    const params = idParam.extend({ stageId }).parse(request.params);
    const body = z.object({ runId: z.string().uuid() }).parse(request.body);
    return opts.stages.revive(currentUser(request).accountId, params.id, params.stageId, body.runId);
  });
}
