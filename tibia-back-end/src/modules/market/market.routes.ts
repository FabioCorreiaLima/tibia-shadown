import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam, paginationQuery } from "../../shared/http/pagination.js";
import { MARKET_RULES, type MarketService } from "./market.service.js";

const listQuery = paginationQuery.extend({
  itemId: z.coerce.number().int().positive().optional(),
  search: z.string().trim().max(60).optional(),
});
const sellBody = z.object({
  item: z.string().min(1).max(64).regex(/^[a-z0-9_]+$/),
  quantity: z.number().int().min(1).max(MARKET_RULES.maxQuantity),
  price: z.number().int().min(MARKET_RULES.minPrice).max(MARKET_RULES.maxPrice),
  /** The place in the bag, for equipment: two swords may not be equally good. */
  index: z.number().int().min(0).max(999).optional(),
  currency: z.enum(MARKET_RULES.currencies).default("gems"),
});
const listingParams = z.object({ id: z.coerce.number().int().positive(), listingId: z.coerce.number().int().positive() });

export async function marketRoutes(app: FastifyInstance, opts: { market: MarketService }) {
  app.get("/market", async (request) => opts.market.list(listQuery.parse(request.query)));

  app.get("/players/:id/market", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.market.mine(currentUser(request).accountId, id);
  });

  app.post("/players/:id/market", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.market.sell(currentUser(request).accountId, id, sellBody.parse(request.body));
  });

  app.post("/players/:id/market/:listingId/buy", { preHandler: requireAuth }, async (request) => {
    const { id, listingId } = listingParams.parse(request.params);
    return opts.market.buy(currentUser(request).accountId, id, listingId);
  });

  app.post("/players/:id/market/:listingId/cancel", { preHandler: requireAuth }, async (request) => {
    const { id, listingId } = listingParams.parse(request.params);
    return opts.market.cancel(currentUser(request).accountId, id, listingId);
  });
}
