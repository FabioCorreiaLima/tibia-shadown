import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { GameStateService } from "./game-state.service.js";

const saveBody = z.object({ state: z.record(z.string(), z.unknown()) });

export async function gameStateRoutes(app: FastifyInstance, opts: { gameState: GameStateService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/state", async (request, reply) => {
    const { id } = idParam.parse(request.params);
    const saved = await opts.gameState.load(currentUser(request).accountId, id);
    if (!saved) return reply.status(204).send();
    return saved;
  });

  app.put("/players/:id/state", async (request) => {
    const { id } = idParam.parse(request.params);
    const { state } = saveBody.parse(request.body);
    return opts.gameState.save(currentUser(request).accountId, id, state);
  });
}
