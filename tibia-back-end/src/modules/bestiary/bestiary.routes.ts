import type { FastifyInstance } from "fastify";
import { keyInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { BestiaryService } from "./bestiary.service.js";

export async function bestiaryRoutes(app: FastifyInstance, opts: { bestiary: BestiaryService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/bestiary", async (request) => opts.bestiary.status(...ownCharacter(request)));

  app.post("/players/:id/bestiary/:monster/claim", async (request) =>
    opts.bestiary.claim(...ownCharacter(request), keyInAddress(request, "monster")));
}
