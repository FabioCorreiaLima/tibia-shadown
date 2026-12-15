import type { FastifyInstance } from "fastify";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { InventoryService } from "./inventory.service.js";

export async function inventoryRoutes(app: FastifyInstance, opts: { inventory: InventoryService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/inventory", async (request) =>
    opts.inventory.bag(currentUser(request).accountId, idParam.parse(request.params).id));

  app.get("/players/:id/equipment", async (request) =>
    opts.inventory.equipment(currentUser(request).accountId, idParam.parse(request.params).id));

  app.get("/players/:id/spells", async (request) =>
    opts.inventory.spellbook(currentUser(request).accountId, idParam.parse(request.params).id));
}
