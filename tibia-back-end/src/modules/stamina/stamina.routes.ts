import type { FastifyInstance } from "fastify";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { StaminaService } from "./stamina.service.js";

export async function staminaRoutes(app: FastifyInstance, opts: { stamina: StaminaService }) {
  app.get("/players/:id/stamina", { preHandler: requireAuth }, async (request) =>
    opts.stamina.status(...ownCharacter(request)));
}
