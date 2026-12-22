import type { FastifyInstance, FastifyReply, FastifyRequest } from "fastify";

/** Answers carry a player's own data unless their route says otherwise, so no browser or proxy keeps them. */
export function neverStoreByDefault(app: FastifyInstance) {
  app.addHook("onSend", async (_request, reply) => {
    if (!reply.hasHeader("cache-control")) reply.header("cache-control", "no-store");
  });
}

/** preHandler for public answers, equal for everyone, that a browser may reuse for some seconds. */
export function publicFor(seconds: number) {
  return async (_request: FastifyRequest, reply: FastifyReply) => {
    reply.header("cache-control", `public, max-age=${seconds}`);
  };
}
