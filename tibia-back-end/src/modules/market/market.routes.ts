import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { bagIndex, itemKey } from "../../shared/http/fields.js";
import { currentUser, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { paginationQuery } from "../../shared/http/pagination.js";
import { MARKET_RULES, type MarketService } from "./market.service.js";

const listQuery = paginationQuery.extend({
  itemId: z.coerce.number().int().positive().optional(),
  search: z.string().trim().max(60).optional(),
});
const sellBody = z.object({
  item: itemKey,
  quantity: z.number().int().min(1).max(MARKET_RULES.maxQuantity),
  price: z.number().int().min(MARKET_RULES.minPrice).max(MARKET_RULES.maxPrice),
  /** The place in the bag, for equipment: two swords may not be equally good. */
  index: bagIndex.optional(),
  currency: z.enum(MARKET_RULES.currencies).default("gems"),
});
const listingParams = z.object({ id: z.coerce.number().int().positive(), listingId: z.coerce.number().int().positive() });

export async function marketRoutes(app: FastifyInstance, opts: { market: MarketService }) {
  app.get("/market", async (request) => opts.market.list(listQuery.parse(request.query)));

  app.get("/players/:id/market", { preHandler: requireAuth }, async (request) =>
    opts.market.mine(...ownCharacter(request)));

  app.post("/players/:id/market", { preHandler: requireAuth }, async (request) =>
    opts.market.sell(...ownCharacter(request), sellBody.parse(request.body)));

  app.post("/players/:id/market/:listingId/buy", { preHandler: requireAuth }, async (request) => {
    const { id, listingId } = listingParams.parse(request.params);
    return opts.market.buy(currentUser(request).accountId, id, listingId);
  });

  app.post("/players/:id/market/:listingId/cancel", { preHandler: requireAuth }, async (request) => {
    const { id, listingId } = listingParams.parse(request.params);
    return opts.market.cancel(currentUser(request).accountId, id, listingId);
  });
}
