import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { EnchantmentService } from "./enchantment.service.js";

const enchantBody = z.object({ kind: z.string().min(1).max(32).regex(/^[a-z_]+$/) });

export async function enchantmentRoutes(app: FastifyInstance, opts: { enchantments: EnchantmentService }) {
  app.get("/players/:id/enchantments", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.enchantments.status(currentUser(request).accountId, id);
  });

  app.post("/players/:id/enchantments", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    const { kind } = enchantBody.parse(request.body);
    return opts.enchantments.apply(currentUser(request).accountId, id, kind);
  });
}
