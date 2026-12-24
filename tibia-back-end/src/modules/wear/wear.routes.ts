import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { gameKey } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { WearService } from "./wear.service.js";

/** Without an item, everything the character has is repaired. */
const repairBody = z.strictObject({ item: gameKey.optional() });

export async function wearRoutes(app: FastifyInstance, opts: { wear: WearService }) {
  app.get("/players/:id/wear", { preHandler: requireAuth }, async (request) =>
    opts.wear.status(...ownCharacter(request)));

  app.post("/players/:id/wear/repair", { preHandler: requireAuth }, async (request) => {
    const { item } = repairBody.parse(request.body ?? {});
    return opts.wear.repair(...ownCharacter(request), item);
  });
}
