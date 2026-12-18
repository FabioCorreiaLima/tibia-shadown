import type { FastifyInstance } from "fastify";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { LoyaltyService } from "./loyalty.service.js";

export async function loyaltyRoutes(app: FastifyInstance, opts: { loyalty: LoyaltyService }) {
  app.get("/players/:id/loyalty", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.loyalty.status(currentUser(request).accountId, id);
  });
}
