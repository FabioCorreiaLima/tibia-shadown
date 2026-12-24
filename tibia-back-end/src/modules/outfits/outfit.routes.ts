import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { gameKey } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { OutfitService } from "./outfit.service.js";

const outfitBody = z.strictObject({ outfit: gameKey });

export async function outfitRoutes(app: FastifyInstance, opts: { outfits: OutfitService }) {
  app.get("/players/:id/outfits", { preHandler: requireAuth }, async (request) =>
    opts.outfits.status(...ownCharacter(request)));

  app.post("/players/:id/outfits/buy", { preHandler: requireAuth }, async (request) => {
    const { outfit } = outfitBody.parse(request.body);
    return opts.outfits.buy(...ownCharacter(request), outfit);
  });

  app.post("/players/:id/outfits/wear", { preHandler: requireAuth }, async (request) => {
    const { outfit } = outfitBody.parse(request.body);
    return opts.outfits.wear(...ownCharacter(request), outfit);
  });
}
