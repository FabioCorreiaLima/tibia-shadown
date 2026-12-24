import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { bagIndex, gameKey, MOST_AT_ONCE, quantityUpTo } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { ForgeService } from "./forge.service.js";

const forgeBody = z.strictObject({ item: gameKey });

const dismantleBody = forgeBody.extend({
  index: bagIndex,
  quantity: quantityUpTo(MOST_AT_ONCE),
});

export async function forgeRoutes(app: FastifyInstance, opts: { forge: ForgeService }) {
  app.get("/players/:id/forge", { preHandler: requireAuth }, async (request) =>
    opts.forge.status(...ownCharacter(request)));

  app.post("/players/:id/forge/dismantle", { preHandler: requireAuth }, async (request) => {
    const { index, item, quantity } = dismantleBody.parse(request.body);
    return opts.forge.dismantle(...ownCharacter(request), index, item, quantity);
  });

  app.post("/players/:id/forge", { preHandler: requireAuth }, async (request) => {
    const { item } = forgeBody.parse(request.body);
    return opts.forge.tryUpgrade(...ownCharacter(request), item);
  });

  app.post("/players/:id/forge/rarity", { preHandler: requireAuth }, async (request) => {
    const { item } = forgeBody.parse(request.body);
    return opts.forge.raiseRarity(...ownCharacter(request), item);
  });
}
