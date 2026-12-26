import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, idInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { gameKey } from "../../shared/http/fields.js";
import type { GemShopService } from "./gem-shop.service.js";

const buyBody = z.strictObject({ pack: gameKey });
/** Only the id is read, from the address; what happened is asked to the payment company. */
const noticeQuery = z.object({ "data.id": z.string().min(1).max(64).regex(/^[A-Za-z0-9_-]+$/) });
const noticeHeaders = z.object({ "x-signature": z.string().max(300).default(""), "x-request-id": z.string().max(100).default("") });

export async function gemShopRoutes(app: FastifyInstance, opts: { gemShop: GemShopService }) {
  app.get("/players/:id/gem-shop", { preHandler: requireAuth }, async (request) => opts.gemShop.shop(...ownCharacter(request)));

  app.post("/players/:id/gem-shop", { preHandler: requireAuth }, async (request, reply) =>
    reply.status(201).send(await opts.gemShop.buy(currentUser(request), idInAddress(request, "id"), buyBody.parse(request.body).pack)));

  app.get("/players/:id/gem-shop/:orderId", { preHandler: requireAuth }, async (request) =>
    opts.gemShop.order(...ownCharacter(request), idInAddress(request, "orderId")));

  app.post("/payments/mercado-pago", async (request) => {
    const { "data.id": paymentId } = noticeQuery.parse(request.query);
    const { "x-signature": signature, "x-request-id": requestId } = noticeHeaders.parse(request.headers);
    await opts.gemShop.notice({ paymentId, signature, requestId });
    return { received: true };
  });
}
