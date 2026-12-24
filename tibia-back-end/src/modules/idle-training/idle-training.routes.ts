import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { gameKey } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { IdleTrainingService } from "./idle-training.service.js";

/** With a stage the character hunts there; without one it trains at the camp. */
const startBody = z.strictObject({ stageId: gameKey.optional() });

export async function idleTrainingRoutes(app: FastifyInstance, opts: { idleTraining: IdleTrainingService }) {
  app.get("/players/:id/training", { preHandler: requireAuth }, async (request) =>
    opts.idleTraining.status(...ownCharacter(request)));

  app.post("/players/:id/training/start", { preHandler: requireAuth }, async (request, reply) => {
    const { stageId } = startBody.parse(request.body ?? {});
    return reply.status(201).send(await opts.idleTraining.start(...ownCharacter(request), stageId));
  });

  app.post("/players/:id/training/claim", { preHandler: requireAuth }, async (request) =>
    opts.idleTraining.claim(...ownCharacter(request)));
}
