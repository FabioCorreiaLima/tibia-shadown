import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam } from "../../shared/http/pagination.js";
import type { PlayerService } from "./player.service.js";

// Letters, spaces, apostrophes and hyphens, like the names on the site.
export const CHARACTER_NAME = z.string().trim().min(3).max(29)
  .regex(/^[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ' -]*$/, "Use only letters, spaces, ' and -");

const createBody = z.object({
  name: CHARACTER_NAME,
  vocationId: z.number().int().positive(),
  sex: z.number().int().min(0).max(1).optional(),
  townId: z.number().int().positive().nullable().optional(),
  serverId: z.number().int().positive().nullable().optional(),
});

const nonNegative = z.number().int().min(0);
const progressBody = z
  .object({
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
    currentLocationId: z.number().int().positive().nullable(),
  })
  .partial()
  .strict();

export async function playerRoutes(app: FastifyInstance, opts: { players: PlayerService }) {
  app.addHook("preHandler", requireAuth);

  app.get("/players", async (request) => {
    return { items: await opts.players.list(currentUser(request).accountId) };
  });

  app.post("/players", async (request, reply) => {
    const body = createBody.parse(request.body);
    const player = await opts.players.create(currentUser(request).accountId, body);
    return reply.status(201).send(player);
  });

  app.get("/players/:id", async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.players.getOwned(currentUser(request).accountId, id);
  });

  app.patch("/players/:id/progress", async (request) => {
    const { id } = idParam.parse(request.params);
    const body = progressBody.parse(request.body);
    return opts.players.saveProgress(currentUser(request).accountId, id, body);
  });
}
