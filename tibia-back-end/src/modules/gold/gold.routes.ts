import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { bagIndex, gameKey, quantityUpTo } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { GOLD_RULES, type GoldService } from "./gold.service.js";

const quantity = quantityUpTo(GOLD_RULES.maxQuantity).default(1);
const buyBody = z.strictObject({ merchant: z.string().max(64).default(""), item: gameKey, quantity });
/** `index` is the place in the bag, for equipment: two swords may not be equally good. */
const sellBody = z.strictObject({ item: gameKey, quantity, index: bagIndex.optional() });

export async function goldRoutes(app: FastifyInstance, opts: { gold: GoldService }) {
  app.get("/players/:id/gold", { preHandler: requireAuth }, async (request) =>
    opts.gold.wallet(...ownCharacter(request)));

  app.post("/players/:id/gold/daily", { preHandler: requireAuth }, async (request) =>
    opts.gold.claimDaily(...ownCharacter(request)));

  app.post("/players/:id/shop/buy", { preHandler: requireAuth }, async (request) => {
    const body = buyBody.parse(request.body);
    return opts.gold.buyFromMerchant(...ownCharacter(request), body.merchant, body.item, body.quantity);
  });

  app.post("/players/:id/shop/sell", { preHandler: requireAuth }, async (request) => {
    const body = sellBody.parse(request.body);
    return opts.gold.sellToMerchant(...ownCharacter(request), body.item, body.quantity, body.index);
  });
}
