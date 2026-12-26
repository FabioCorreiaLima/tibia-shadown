import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { gameKey } from "../../shared/http/fields.js";
import type { LootFilterService } from "./loot-filter.service.js";

const filterBody = z.strictObject({ item: gameKey, ignored: z.boolean() });

export async function lootFilterRoutes(app: FastifyInstance, opts: { lootFilter: LootFilterService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/loot-filter", async (request) => opts.lootFilter.status(...ownCharacter(request)));

  app.post("/players/:id/loot-filter", async (request) => {
    const { item, ignored } = filterBody.parse(request.body);
    return opts.lootFilter.set(...ownCharacter(request), item, ignored);
  });
}
