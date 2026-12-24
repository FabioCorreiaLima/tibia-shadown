import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { gameKey } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { RouletteService } from "./roulette.service.js";

const spinBody = z.strictObject({ wheel: gameKey });

export async function rouletteRoutes(app: FastifyInstance, opts: { roulette: RouletteService }) {
  app.get("/players/:id/roulette", { preHandler: requireAuth }, async (request) => opts.roulette.view(...ownCharacter(request)));

  app.post("/players/:id/roulette/spin", { preHandler: requireAuth }, async (request) => {
    const { wheel } = spinBody.parse(request.body);
    return opts.roulette.spin(...ownCharacter(request), wheel);
  });
}
