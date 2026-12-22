import { createHash } from "node:crypto";
import type { FastifyInstance } from "fastify";
import type { GameContent } from "./content.repository.js";
import type { ContentService } from "./content.service.js";

/** The same content object is served until something changes, so its tag is worked out once. */
const tags = new WeakMap<GameContent, string>();
function tagOf(content: GameContent): string {
  let tag = tags.get(content);
  if (!tag) tags.set(content, tag = `"${createHash("sha256").update(JSON.stringify(content)).digest("base64url").slice(0, 22)}"`);
  return tag;
}

/** Proxies that compress an answer mark its tag as weak (W/). */
const sameTag = (sent: string | undefined, etag: string) =>
  (sent ?? "").split(",").some((tag) => tag.trim().replace(/^W\//, "") === etag);

/**
 * Game content (items, merchants, vocations, spells and talents). Public: it holds no player data.
 * The game asks for the version first and downloads everything only when the
 * version changed.
 */
export async function contentRoutes(app: FastifyInstance, opts: { content: ContentService }) {
  app.get("/content/version", async () => ({ version: await opts.content.version() }));
  app.get("/content", async (request, reply) => {
    const content = await opts.content.get();
    // The browser keeps its copy but asks each time; the same content costs an empty answer.
    const etag = tagOf(content);
    reply.header("cache-control", "public, no-cache").header("etag", etag);
    if (sameTag(request.headers["if-none-match"], etag)) return reply.status(304).send();
    return content;
  });
}
