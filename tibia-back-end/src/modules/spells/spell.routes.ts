import type { FastifyInstance } from "fastify";
import { z } from "zod";
import type { SpellRepository } from "./spell.repository.js";

const listQuery = z.object({ vocation: z.string().trim().max(30).optional() });

export async function spellRoutes(app: FastifyInstance, opts: { spells: SpellRepository }) {
  app.get("/spells", async (request) => ({ items: await opts.spells.list(listQuery.parse(request.query).vocation) }));
}
