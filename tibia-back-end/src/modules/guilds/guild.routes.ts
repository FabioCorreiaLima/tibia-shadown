import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { idInAddress, ownCharacter, requireAuth } from "../../shared/http/auth.js";
import { rowId, searchText } from "../../shared/http/fields.js";
import type { GuildService } from "./guild.service.js";

const searchQuery = z.object({ search: searchText.default("") });
const createBody = z.strictObject({ name: z.string().max(60), description: z.string().max(500).optional().default("") });
const requestBody = z.strictObject({ guildId: rowId });

export async function guildRoutes(app: FastifyInstance, opts: { guilds: GuildService }) {
  app.addHook("preHandler", requireAuth);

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

  app.post("/players/:id/guild/requests/:requestId/accept", async (request) =>
    opts.guilds.answer(...ownCharacter(request), idInAddress(request, "requestId"), true));

  app.post("/players/:id/guild/requests/:requestId/reject", async (request) =>
    opts.guilds.answer(...ownCharacter(request), idInAddress(request, "requestId"), false));

  app.post("/players/:id/guild/leave", async (request) =>
    opts.guilds.leave(...ownCharacter(request)));

  app.post("/players/:id/guild/members/:memberId/remove", async (request) =>
    opts.guilds.remove(...ownCharacter(request), idInAddress(request, "memberId")));
}
