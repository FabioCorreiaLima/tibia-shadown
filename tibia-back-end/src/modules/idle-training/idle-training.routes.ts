import type { FastifyInstance } from "fastify";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { IdleTrainingService } from "./idle-training.service.js";

export async function idleTrainingRoutes(app: FastifyInstance, opts: { idleTraining: IdleTrainingService }) {
  app.get("/players/:id/training", { preHandler: requireAuth }, async (request) =>
    opts.idleTraining.status(...ownCharacter(request)));

  app.post("/players/:id/training/start", { preHandler: requireAuth }, async (request, reply) => {
    return reply.status(201).send(await opts.idleTraining.start(...ownCharacter(request)));
  });

  app.post("/players/:id/training/claim", { preHandler: requireAuth }, async (request) =>
    opts.idleTraining.claim(...ownCharacter(request)));
}
