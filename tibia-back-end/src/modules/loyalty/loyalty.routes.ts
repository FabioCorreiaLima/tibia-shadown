import type { FastifyInstance } from "fastify";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { LoyaltyService } from "./loyalty.service.js";

export async function loyaltyRoutes(app: FastifyInstance, opts: { loyalty: LoyaltyService }) {
  app.get("/players/:id/loyalty", { preHandler: requireAuth }, async (request) =>
    opts.loyalty.status(...ownCharacter(request)));
}
