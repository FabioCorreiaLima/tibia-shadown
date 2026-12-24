import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { addressId, bagIndex, gameKey, quantityUpTo, searchText } from "../../shared/http/fields.js";
import { idInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { paginationQuery } from "../../shared/http/pagination.js";
import { MARKET_RULES, type MarketService } from "./market.service.js";

const listQuery = paginationQuery.extend({
  itemId: addressId.optional(),
  search: searchText,
  type: gameKey.optional(),
  vocation: gameKey.optional(),
});
const sellBody = z.strictObject({
  item: gameKey,
  quantity: quantityUpTo(MARKET_RULES.maxQuantity),
  price: z.number().int().min(MARKET_RULES.minPrice).max(MARKET_RULES.maxPrice),
  /** The place in the bag, for equipment: two swords may not be equally good. */
  index: bagIndex.optional(),
  currency: z.enum(MARKET_RULES.currencies).default("gems"),
});

export async function marketRoutes(app: FastifyInstance, opts: { market: MarketService }) {
  app.get("/market", async (request) => opts.market.list(listQuery.parse(request.query)));

  app.get("/players/:id/market", { preHandler: requireAuth }, async (request) =>
    opts.market.mine(...ownCharacter(request)));

  app.post("/players/:id/market", { preHandler: requireAuth }, async (request) =>
    opts.market.sell(...ownCharacter(request), sellBody.parse(request.body)));

  app.post("/players/:id/market/:listingId/buy", { preHandler: requireAuth }, async (request) =>
    opts.market.buy(...ownCharacter(request), idInAddress(request, "listingId")));

  app.post("/players/:id/market/:listingId/cancel", { preHandler: requireAuth }, async (request) =>
    opts.market.cancel(...ownCharacter(request), idInAddress(request, "listingId")));
}
