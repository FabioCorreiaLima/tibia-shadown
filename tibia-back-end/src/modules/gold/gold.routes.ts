import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import { GOLD_RULES, type GoldService } from "./gold.service.js";

const itemKey = z.string().min(1).max(64).regex(/^[a-z0-9_]+$/);
const quantity = z.number().int().min(1).max(GOLD_RULES.maxQuantity).default(1);
const buyBody = z.object({ merchant: z.string().max(64).default(""), item: itemKey, quantity });
/** `index` is the place in the bag, for equipment: two swords may not be equally good. */
const sellBody = z.object({ item: itemKey, quantity, index: z.number().int().min(0).max(999).optional() });

export async function goldRoutes(app: FastifyInstance, opts: { gold: GoldService }) {
  app.get("/players/:id/gold", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.gold.wallet(currentUser(request).accountId, id);
  });

  app.post("/players/:id/gold/daily", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.gold.claimDaily(currentUser(request).accountId, id);
  });

  app.post("/players/:id/shop/buy", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const body = buyBody.parse(request.body);
    return opts.gold.buyFromMerchant(currentUser(request).accountId, id, body.merchant, body.item, body.quantity);
  });

  app.post("/players/:id/shop/sell", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const body = sellBody.parse(request.body);
    return opts.gold.sellToMerchant(currentUser(request).accountId, id, body.item, body.quantity, body.index);
  });
}
