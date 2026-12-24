import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { gameKey } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { EnchantmentService } from "./enchantment.service.js";

const enchantBody = z.strictObject({ kind: gameKey });

export async function enchantmentRoutes(app: FastifyInstance, opts: { enchantments: EnchantmentService }) {
  app.get("/players/:id/enchantments", { preHandler: requireAuth }, async (request) =>
    opts.enchantments.status(...ownCharacter(request)));

  app.post("/players/:id/enchantments", { preHandler: requireAuth }, async (request) => {
    const { kind } = enchantBody.parse(request.body);
    return opts.enchantments.apply(...ownCharacter(request), kind);
  });
}
