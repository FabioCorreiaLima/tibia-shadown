import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { OutfitService } from "./outfit.service.js";

const outfitBody = z.object({ outfit: z.string().min(1).max(32).regex(/^[a-z_]+$/) });

export async function outfitRoutes(app: FastifyInstance, opts: { outfits: OutfitService }) {
  app.get("/players/:id/outfits", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.outfits.status(currentUser(request).accountId, id);
  });

  app.post("/players/:id/outfits/buy", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { outfit } = outfitBody.parse(request.body);
    return opts.outfits.buy(currentUser(request).accountId, id, outfit);
  });

  app.post("/players/:id/outfits/wear", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { outfit } = outfitBody.parse(request.body);
    return opts.outfits.wear(currentUser(request).accountId, id, outfit);
  });
}
