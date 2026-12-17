import type { FastifyInstance } from "fastify";
import type { ContentService } from "./content.service.js";

/**
 * Game content (items, merchants, vocations, spells and talents). Public: it holds no player data.
 * The game asks for the version first and downloads everything only when the
 * version changed.
 */
export async function contentRoutes(app: FastifyInstance, opts: { content: ContentService }) {
  app.get("/content/version", async () => ({ version: await opts.content.version() }));
  app.get("/content", async () => opts.content.get());
}
