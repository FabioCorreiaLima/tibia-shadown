import type { FastifyInstance } from "fastify";
import { keyInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { QuestService } from "./quest.service.js";

export async function questRoutes(app: FastifyInstance, opts: { quests: QuestService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/quests", async (request) => opts.quests.status(...ownCharacter(request)));

  app.post("/players/:id/quests/:quest/claim", async (request) =>
    opts.quests.claim(...ownCharacter(request), keyInAddress(request, "quest")));
}
