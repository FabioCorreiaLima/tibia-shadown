import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { ForgeService } from "./forge.service.js";

const forgeBody = z.object({ item: z.string().min(1).max(64).regex(/^[a-z0-9_]+$/) });

export async function forgeRoutes(app: FastifyInstance, opts: { forge: ForgeService }) {
  app.get("/players/:id/forge", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.forge.status(currentUser(request).accountId, id);
  });

  app.post("/players/:id/forge", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { item } = forgeBody.parse(request.body);
    return opts.forge.tryUpgrade(currentUser(request).accountId, id, item);
  });
}
