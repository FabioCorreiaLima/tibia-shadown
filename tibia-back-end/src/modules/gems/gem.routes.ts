import type { FastifyInstance } from "fastify";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { GemService } from "./gem.service.js";

export async function gemRoutes(app: FastifyInstance, opts: { gems: GemService }) {
  app.get("/players/:id/gems", { preHandler: requireAuth }, async (request) =>
    opts.gems.wallet(...ownCharacter(request)));
}
