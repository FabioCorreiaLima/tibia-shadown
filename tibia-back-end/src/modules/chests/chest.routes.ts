import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import { CHEST_RULES } from "./chest-rules.js";
import type { ChestService } from "./chest.service.js";

const openBody = z.object({ chest: z.string().min(1).max(32) });

export async function chestRoutes(app: FastifyInstance, opts: { chests: ChestService }) {
  // What each chest can give, and the chance of each rarity. The keys are in the bag.
  app.get("/chests", async () => CHEST_RULES);

  app.post("/players/:id/chests/open", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { chest } = openBody.parse(request.body);
    return opts.chests.open(currentUser(request).accountId, id, chest);
  });
}
