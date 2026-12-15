import type { FastifyInstance } from "fastify";
import type { VocationRepository } from "./vocation.repository.js";

export async function vocationRoutes(app: FastifyInstance, opts: { vocations: VocationRepository }) {
  app.get("/vocations", async () => ({ items: await opts.vocations.list() }));
}
