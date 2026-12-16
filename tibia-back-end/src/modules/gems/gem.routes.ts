import type { FastifyInstance } from "fastify";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { GemService } from "./gem.service.js";

export async function gemRoutes(app: FastifyInstance, opts: { gems: GemService }) {
  app.get("/players/:id/gems", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.gems.wallet(currentUser(request).accountId, id);
  });
}
