import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { PlayerItemsService } from "./player-items.service.js";

const index = z.number().int().min(0).max(999);
const indexBody = z.object({ index });
const unequipBody = z.object({ slot: z.string().min(1).max(20).regex(/^[a-z]+$/) });
const moveBody = z.object({ from: index, to: index });
// `item` is what the player saw at that place: if the bag changed, nothing is destroyed.
const discardBody = z.object({ index, item: z.string().min(1).max(64).optional(), quantity: z.number().int().min(1).max(10_000) });

const lockBody = z.union([
  z.object({ index, locked: z.boolean() }),
  z.object({ slot: unequipBody.shape.slot, locked: z.boolean() }),
]);

/** The bag and gear as the game plays them; each change is checked on the server. */
export async function playerItemsRoutes(app: FastifyInstance, opts: { items: PlayerItemsService }) {
  app.addHook("preHandler", requireAuth);
  const items = opts.items;
  const who = (request: FastifyRequest) => [currentUser(request).accountId, idParam.parse(request.params).id] as const;

  app.get("/players/:id/items", async (request) => items.view(...who(request)));

  app.post("/players/:id/items/equip", async (request) =>
    items.equip(...who(request), indexBody.parse(request.body).index));

  app.post("/players/:id/items/unequip", async (request) =>
    items.unequip(...who(request), unequipBody.parse(request.body).slot));

  app.post("/players/:id/items/move", async (request) => {
    const body = moveBody.parse(request.body);
    return items.move(...who(request), body.from, body.to);
  });

  app.post("/players/:id/items/use", async (request) =>
    items.use(...who(request), indexBody.parse(request.body).index));

  app.post("/players/:id/items/lock", async (request) => {
    const { locked, ...where } = lockBody.parse(request.body);
    return items.lock(...who(request), where, locked);
  });

  app.post("/players/:id/items/discard", async (request) => {
    const body = discardBody.parse(request.body);
    return items.discard(...who(request), body.index, body.quantity, body.item);
  });
}
