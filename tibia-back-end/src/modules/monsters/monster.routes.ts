import type { FastifyInstance } from "fastify";
import { searchText } from "../../shared/http/fields.js";
import { idParam, paginationQuery } from "../../shared/http/pagination.js";
import type { MonsterService } from "./monster.service.js";

const listQuery = paginationQuery.extend({ search: searchText });

export async function monsterRoutes(app: FastifyInstance, opts: { monsters: MonsterService }) {
  app.get("/monsters", async (request) => opts.monsters.list(listQuery.parse(request.query)));
  app.get("/monsters/:id", async (request) => opts.monsters.get(idParam.parse(request.params).id));
}
