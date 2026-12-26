import type { FastifyInstance } from "fastify";
import type { UpdateService } from "./update.service.js";

export async function updateRoutes(app: FastifyInstance, opts: { updates: UpdateService }) {
  app.get("/updates", async () => opts.updates.latest());
}
