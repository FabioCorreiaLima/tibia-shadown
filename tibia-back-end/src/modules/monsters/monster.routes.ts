import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { idParam, paginationQuery } from "../../shared/http/pagination.js";
import type { MonsterService } from "./monster.service.js";

const listQuery = paginationQuery.extend({ search: z.string().trim().max(60).optional() });

export async function monsterRoutes(app: FastifyInstance, opts: { monsters: MonsterService }) {
  app.get("/monsters", async (request) => opts.monsters.list(listQuery.parse(request.query)));
  app.get("/monsters/:id", async (request) => opts.monsters.get(idParam.parse(request.params).id));
}
