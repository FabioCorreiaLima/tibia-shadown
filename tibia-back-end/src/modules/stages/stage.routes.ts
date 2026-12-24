import type { FastifyInstance } from "fastify";
import { publicFor } from "../../shared/http/cache.js";
import { z } from "zod";
import { keyInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { dangerLevel, killCount } from "../../shared/http/fields.js";
import type { StageService } from "./stage.service.js";

// Only how the run ended comes from the game. Time, score, experience and gold
// are worked out on the server, so a changed client can't fake them.
const runBody = z.strictObject({
  runId: z.string().uuid(),
  cleared: z.boolean(),
  kills: killCount.default(0),
});

const startBody = z.strictObject({ danger: dangerLevel });
const reviveBody = runBody.pick({ runId: true });

export async function stageRoutes(app: FastifyInstance, opts: { stages: StageService }) {
  app.get("/stages", { preHandler: publicFor(60) }, async () => ({ items: await opts.stages.list() }));

  app.get("/stages/drops", { preHandler: publicFor(300) }, async () => ({ stages: await opts.stages.drops() }));

  app.get("/stages/:stageId/info", { preHandler: publicFor(60) }, async (request) =>
    opts.stages.info(keyInAddress(request, "stageId")));

  app.get("/stages/:stageId/leaderboard", async (request) =>
    ({ items: await opts.stages.leaderboard(keyInAddress(request, "stageId")) }));

  app.get("/players/:id/stages", { preHandler: requireAuth }, async (request) =>
    ({ items: await opts.stages.progress(...ownCharacter(request)) }));

  app.get("/players/:id/stages/danger", { preHandler: requireAuth }, async (request) =>
    opts.stages.dangerLevels(...ownCharacter(request)));

  app.post("/players/:id/stages/:stageId/start", { preHandler: requireAuth }, async (request, reply) => {
    const { danger } = startBody.parse(request.body ?? {});
    const run = await opts.stages.startRun(...ownCharacter(request), keyInAddress(request, "stageId"), danger);
    return reply.status(201).send(run);
  });

  app.post("/players/:id/stages/:stageId/runs", { preHandler: requireAuth }, async (request, reply) => {
    const body = runBody.parse(request.body);
    const { result, progress, ...earned } = await opts.stages.finishRun(
      ...ownCharacter(request), keyInAddress(request, "stageId"), body.runId, body.cleared, body.kills);
    return reply.status(201).send({ ...progress, run: result, ...earned });
  });

  // Getting back up after falling costs gems; the server checks the run and the balance.
  app.post("/players/:id/stages/:stageId/revive", { preHandler: requireAuth }, async (request) => {
    const body = reviveBody.parse(request.body);
    return opts.stages.revive(...ownCharacter(request), keyInAddress(request, "stageId"), body.runId);
  });
}
