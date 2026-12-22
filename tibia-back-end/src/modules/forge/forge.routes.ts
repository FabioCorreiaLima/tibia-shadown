import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { ForgeService } from "./forge.service.js";

const forgeBody = z.object({ item: z.string().min(1).max(64).regex(/^[a-z0-9_]+$/) });

const dismantleBody = forgeBody.extend({
  index: z.number().int().min(0).max(999),
  quantity: z.number().int().min(1).max(10_000),
});

export async function forgeRoutes(app: FastifyInstance, opts: { forge: ForgeService }) {
  app.get("/players/:id/forge", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.forge.status(currentUser(request).accountId, id);
  });

  app.post("/players/:id/forge/dismantle", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { index, item, quantity } = dismantleBody.parse(request.body);
    return opts.forge.dismantle(currentUser(request).accountId, id, index, item, quantity);
  });

  app.post("/players/:id/forge", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { item } = forgeBody.parse(request.body);
    return opts.forge.tryUpgrade(currentUser(request).accountId, id, item);
  });

  app.post("/players/:id/forge/rarity", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { item } = forgeBody.parse(request.body);
    return opts.forge.raiseRarity(currentUser(request).accountId, id, item);
  });
}
