import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { addressId } from "../../shared/http/fields.js";
import { idParam } from "../../shared/http/pagination.js";
import type { NpcService } from "./npc.service.js";

const listQuery = z.object({ locationId: addressId.optional() });

export async function npcRoutes(app: FastifyInstance, opts: { npcs: NpcService }) {
  app.get("/npcs", async (request) => ({ items: await opts.npcs.list(listQuery.parse(request.query).locationId) }));
  app.get("/npcs/:id", async (request) => opts.npcs.get(idParam.parse(request.params).id));
}
