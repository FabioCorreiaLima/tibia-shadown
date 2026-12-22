import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import type { GuildService } from "./guild.service.js";

const searchQuery = z.object({ search: z.string().max(40).optional().default("") });
const createBody = z.object({ name: z.string().max(60), description: z.string().max(500).optional().default("") });
const requestBody = z.object({ guildId: z.coerce.number().int().positive() });
const requestParams = z.object({ id: z.coerce.number().int().positive(), requestId: z.coerce.number().int().positive() });
const memberParams = z.object({ id: z.coerce.number().int().positive(), memberId: z.coerce.number().int().positive() });

export async function guildRoutes(app: FastifyInstance, opts: { guilds: GuildService }) {
  app.addHook("preHandler", requireAuth);
  const account = (request: Parameters<typeof currentUser>[0]) => currentUser(request).accountId;

  app.get("/guilds", async (request) => ({ items: await opts.guilds.list(searchQuery.parse(request.query).search) }));

  app.get("/players/:id/guild", async (request) =>
    opts.guilds.mine(...ownCharacter(request)));

  app.post("/players/:id/guild", async (request, reply) => {
    const { name, description } = createBody.parse(request.body);
    return reply.status(201).send(await opts.guilds.create(...ownCharacter(request), name, description));
  });

  app.post("/players/:id/guild/requests", async (request) =>
    opts.guilds.request(...ownCharacter(request), requestBody.parse(request.body).guildId));

  app.delete("/players/:id/guild/requests", async (request) =>
    opts.guilds.cancelRequest(...ownCharacter(request)));

  app.post("/players/:id/guild/requests/:requestId/accept", async (request) => {
    const { id, requestId } = requestParams.parse(request.params);
    return opts.guilds.answer(account(request), id, requestId, true);
  });

  app.post("/players/:id/guild/requests/:requestId/reject", async (request) => {
    const { id, requestId } = requestParams.parse(request.params);
    return opts.guilds.answer(account(request), id, requestId, false);
  });

  app.post("/players/:id/guild/leave", async (request) =>
    opts.guilds.leave(...ownCharacter(request)));

  app.post("/players/:id/guild/members/:memberId/remove", async (request) => {
    const { id, memberId } = memberParams.parse(request.params);
    return opts.guilds.remove(account(request), id, memberId);
  });
}
