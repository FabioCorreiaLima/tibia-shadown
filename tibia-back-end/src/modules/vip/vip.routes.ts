import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { gameKey } from "../../shared/http/fields.js";
import type { VipService } from "./vip.service.js";

const buyBody = z.strictObject({ plan: gameKey });

export async function vipRoutes(app: FastifyInstance, opts: { vip: VipService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players/:id/vip", async (request) => opts.vip.status(...ownCharacter(request)));

  app.post("/players/:id/vip", async (request) =>
    opts.vip.buy(...ownCharacter(request), buyBody.parse(request.body).plan));
}
