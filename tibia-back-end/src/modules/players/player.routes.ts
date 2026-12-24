import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { rowId } from "../../shared/http/fields.js";
import { currentUser, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { NAME_LETTERS, tidyName } from "../../shared/text.js";
import { PlayerService } from "./player.service.js";
import { UNLOCK_RULES } from "./unlock-rules.js";

// Letters, spaces, apostrophes and hyphens, like the names on the site.
export const CHARACTER_NAME = z.string().overwrite(tidyName).min(3).max(29)
  .regex(new RegExp(`^[${NAME_LETTERS}][${NAME_LETTERS}' -]*$`), "Use only letters, spaces, ' and -");

const createBody = z.strictObject({
  name: CHARACTER_NAME,
  vocationId: rowId,
  sex: z.number().int().min(0).max(1).optional(),
  townId: rowId.nullable().optional(),
  serverId: rowId.nullable().optional(),
});

const nonNegative = z.number().int().min(0);
const progressBody = z
  .strictObject({
    level: z.number().int().min(1).max(5000),
    experience: nonNegative,
    health: nonNegative,
    healthMax: z.number().int().min(1),
    mana: nonNegative,
    manaMax: nonNegative,
    magicLevel: nonNegative.max(200),
    skillAttack: nonNegative.max(200),
    skillDefense: nonNegative.max(200),
    balance: nonNegative,
    currentLocationId: rowId.nullable(),
  })
  .partial();

export async function playerRoutes(app: FastifyInstance, opts: { players: PlayerService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players", async (request) =>
    ({ items: await opts.players.list(currentUser(request).accountId), limit: PlayerService.MAX_PLAYERS_PER_ACCOUNT, unlocks: UNLOCK_RULES }));

  app.post("/players", async (request, reply) => {
    const body = createBody.parse(request.body);
    const player = await opts.players.create(currentUser(request).accountId, body);
    return reply.status(201).send(player);
  });

  app.get("/players/:id", async (request) =>
    opts.players.getOwned(...ownCharacter(request)));

  app.patch("/players/:id/progress", async (request) => {
    const body = progressBody.parse(request.body);
    return opts.players.saveProgress(...ownCharacter(request), body);
  });
}
