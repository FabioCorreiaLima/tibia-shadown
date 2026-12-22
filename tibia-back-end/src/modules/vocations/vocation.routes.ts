import type { FastifyInstance } from "fastify";
import { publicFor } from "../../shared/http/cache.js";
import type { VocationRepository } from "./vocation.repository.js";

export async function vocationRoutes(app: FastifyInstance, opts: { vocations: VocationRepository }) {
  app.get("/vocations", { preHandler: publicFor(300) }, async () => ({ items: await opts.vocations.list() }));
}
