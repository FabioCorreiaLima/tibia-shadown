import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { currentUser, requireAuth } from "../../shared/http/auth.js";
import { idParam, paginationQuery } from "../../shared/http/pagination.js";
import type { RankingService } from "./ranking.service.js";

const listQuery = paginationQuery.extend({ bracket: z.string().max(10).default("todos") });

export async function rankingRoutes(app: FastifyInstance, opts: { ranking: RankingService }) {
  app.get("/ranking", async (request) => {
    const { bracket, page, pageSize } = listQuery.parse(request.query);
    return opts.ranking.list(bracket, page, pageSize);
  });

  app.get("/players/:id/ranking", { preHandler: requireAuth }, async (request) => {
    const { id } = idParam.parse(request.params);
    return opts.ranking.mine(currentUser(request).accountId, id);
  });
}
