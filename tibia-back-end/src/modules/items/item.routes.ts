import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { idParam, paginationQuery } from "../../shared/http/pagination.js";
import type { ItemService } from "./item.service.js";

const listQuery = paginationQuery.extend({
  type: z.string().trim().max(60).optional(),
  search: z.string().trim().max(60).optional(),
  vocation: z.string().trim().max(30).optional(),
});

export async function itemRoutes(app: FastifyInstance, opts: { items: ItemService }) {
  app.get("/items", async (request) => opts.items.list(listQuery.parse(request.query)));
  app.get("/items/types", async () => ({ items: await opts.items.types() }));
  app.get("/items/:id", async (request) => opts.items.get(idParam.parse(request.params).id));
}
