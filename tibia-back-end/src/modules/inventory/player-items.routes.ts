import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { bagIndex, gameKey, MOST_AT_ONCE, quantityUpTo } from "../../shared/http/fields.js";
import { ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { PotionService } from "../potions/potion.service.js";
import { EQUIPMENT_COLUMNS } from "./worn-gear.js";
import type { PlayerItemsService } from "./player-items.service.js";

const indexBody = z.strictObject({ index: bagIndex });
const unequipBody = z.strictObject({ slot: z.enum(Object.keys(EQUIPMENT_COLUMNS)) });
const moveBody = z.strictObject({ from: bagIndex, to: bagIndex });
// `item` is what the player saw at that place: if the bag changed, nothing is destroyed.
const discardBody = z.strictObject({ index: bagIndex, item: gameKey.optional(), quantity: quantityUpTo(MOST_AT_ONCE) });

const lockBody = z.union([
  z.strictObject({ index: bagIndex, locked: z.boolean() }),
  z.strictObject({ slot: unequipBody.shape.slot, locked: z.boolean() }),
]);

/** The bag and gear as the game plays them; each change is checked on the server. */
export async function playerItemsRoutes(app: FastifyInstance, opts: { items: PlayerItemsService; potions: PotionService }) {
  app.addHook("preHandler", requireAuth);
  const items = opts.items;

  app.get("/players/:id/items", async (request) => items.view(...ownCharacter(request)));

  app.post("/players/:id/items/equip", async (request) =>
    items.equip(...ownCharacter(request), indexBody.parse(request.body).index));

  app.post("/players/:id/items/unequip", async (request) =>
    items.unequip(...ownCharacter(request), unequipBody.parse(request.body).slot));

  app.post("/players/:id/items/move", async (request) => {
    const body = moveBody.parse(request.body);
    return items.move(...ownCharacter(request), body.from, body.to);
  });

  app.post("/players/:id/items/use", async (request) =>
    opts.potions.drink(...ownCharacter(request), indexBody.parse(request.body).index));

  app.post("/players/:id/items/lock", async (request) => {
    const { locked, ...where } = lockBody.parse(request.body);
    return items.lock(...ownCharacter(request), where, locked);
  });

  app.post("/players/:id/items/discard", async (request) => {
    const body = discardBody.parse(request.body);
    return items.discard(...ownCharacter(request), body.index, body.quantity, body.item);
  });
}
