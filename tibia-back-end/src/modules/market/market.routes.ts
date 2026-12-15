import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { paginationQuery } from "../../shared/http/pagination.js";
import type { MarketRepository } from "./market.repository.js";

const listQuery = paginationQuery.extend({
  itemId: z.coerce.number().int().positive().optional(),
  search: z.string().trim().max(60).optional(),
});

export async function marketRoutes(app: FastifyInstance, opts: { market: MarketRepository }) {
  app.get("/market", async (request) => opts.market.list(listQuery.parse(request.query)));
}
