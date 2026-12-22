import type { FastifyInstance } from "fastify";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { InventoryService } from "./inventory.service.js";

export async function inventoryRoutes(app: FastifyInstance, opts: { inventory: InventoryService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/inventory", async (request) =>
    opts.inventory.bag(...ownCharacter(request)));

  app.get("/players/:id/equipment", async (request) =>
    opts.inventory.equipment(...ownCharacter(request)));

  app.get("/players/:id/spells", async (request) =>
    opts.inventory.spellbook(...ownCharacter(request)));
}
