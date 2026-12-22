import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { DuelService } from "./duel.service.js";

const tableQuery = z.object({ season: z.string().regex(/^\d{4}-\d{2}$/).optional() });

export async function duelRoutes(app: FastifyInstance, opts: { duels: DuelService }) {
  app.get("/duels", async (request) => {
    const { season } = tableQuery.parse(request.query);
    return opts.duels.table(season);
  });

  app.get("/players/:id/duels", { preHandler: requireAuth }, async (request) =>
    opts.duels.mine(...ownCharacter(request)));
}
