import type { FastifyInstance } from "fastify";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { IdleTrainingService } from "./idle-training.service.js";

export async function idleTrainingRoutes(app: FastifyInstance, opts: { idleTraining: IdleTrainingService }) {
  app.get("/players/:id/training", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.idleTraining.status(currentUser(request).accountId, id);
  });

  app.post("/players/:id/training/start", { preHandler: requireAuth }, async (request, reply) => {
    const { id } = idParam.parse(request.params);
    return reply.status(201).send(await opts.idleTraining.start(currentUser(request).accountId, id));
  });

  app.post("/players/:id/training/claim", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.idleTraining.claim(currentUser(request).accountId, id);
  });
}
