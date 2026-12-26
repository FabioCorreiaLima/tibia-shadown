import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { idInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { EXCHANGE_RULES, type GemExchangeService } from "./gem-exchange.service.js";

const sellBody = z.strictObject({
  gems: z.number().int().min(EXCHANGE_RULES.minGems).max(EXCHANGE_RULES.maxGems),
  gold: z.number().int().min(EXCHANGE_RULES.minGold).max(EXCHANGE_RULES.maxGold),
});

export async function gemExchangeRoutes(app: FastifyInstance, opts: { exchange: GemExchangeService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/gem-offers", async (request) => opts.exchange.view(...ownCharacter(request)));

  app.post("/players/:id/gem-offers", async (request) => {
    const { gems, gold } = sellBody.parse(request.body);
    return opts.exchange.sell(...ownCharacter(request), gems, gold);
  });

  app.post("/players/:id/gem-offers/:offerId/buy", async (request) =>
    opts.exchange.buy(...ownCharacter(request), idInAddress(request, "offerId")));

  app.post("/players/:id/gem-offers/:offerId/cancel", async (request) =>
    opts.exchange.cancel(...ownCharacter(request), idInAddress(request, "offerId")));
}
