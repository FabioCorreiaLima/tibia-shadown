import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { WearService } from "./wear.service.js";

/** Without an item, everything the character has is repaired. */
const repairBody = z.object({ item: z.string().min(1).max(64).regex(/^[a-z0-9_]+$/).optional() });

export async function wearRoutes(app: FastifyInstance, opts: { wear: WearService }) {
  app.get("/players/:id/wear", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.wear.status(currentUser(request).accountId, id);
  });

  app.post("/players/:id/wear/repair", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { item } = repairBody.parse(request.body ?? {});
    return opts.wear.repair(currentUser(request).accountId, id, item);
  });
}
