import type { FastifyInstance } from "fastify";
import { publicFor } from "../../shared/http/cache.js";
import { z } from "zod";
import { gameKey } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { CHEST_RULES } from "./chest-rules.js";
import type { ChestService } from "./chest.service.js";

const openBody = z.strictObject({ chest: gameKey });

export async function chestRoutes(app: FastifyInstance, opts: { chests: ChestService }) {
  // What each chest can give, and the chance of each rarity. The keys are in the bag.
  app.get("/chests", { preHandler: publicFor(300) }, async () => CHEST_RULES);

  app.post("/players/:id/chests/open", { preHandler: requireAuth }, async (request) => {
    const { chest } = openBody.parse(request.body);
    return opts.chests.open(...ownCharacter(request), chest);
  });
}
