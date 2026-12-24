import type { FastifyInstance } from "fastify";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { TownService } from "./town.service.js";

export async function townRoutes(app: FastifyInstance, opts: { town: TownService }) {
  app.get("/players/:id/town", { preHandler: requireAuth }, async (request) =>
    opts.town.view(...ownCharacter(request)));
}
