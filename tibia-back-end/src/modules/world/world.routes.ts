import type { FastifyInstance } from "fastify";
import type { WorldService } from "./world.service.js";

export async function worldRoutes(app: FastifyInstance, opts: { world: WorldService }) {
  app.get("/servers", async () => ({ items: await opts.world.servers() }));
}
