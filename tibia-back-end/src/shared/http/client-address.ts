import type { FastifyRequest } from "fastify";

/**
 * Who is asking, for the limits per address. Behind Cloudflare (Render is) its
 * own header names the player and a request can't make it up, unlike
 * X-Forwarded-For, where whatever the request says comes first.
 */
export function clientAddress(request: FastifyRequest, behindProxy: boolean): string {
  const named = behindProxy ? request.headers["cf-connecting-ip"] : undefined;
  return typeof named === "string" && named !== "" ? named : request.ip;
}
