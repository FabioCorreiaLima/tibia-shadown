import { isIP } from "node:net";
import type { FastifyRequest } from "fastify";

/**
 * Who is asking, for the limits per address and the bans. Behind Cloudflare
 * (Render is) its own header names the player and a request can't make it up,
 * unlike X-Forwarded-For, where whatever the request says comes first.
 */
export function clientAddress(request: FastifyRequest, behindProxy: boolean): string {
  const named = behindProxy ? request.headers["cf-connecting-ip"] : undefined;
  return networkOf(typeof named === "string" && isIP(named) ? named : request.ip);
}

/**
 * An IPv4 address as it is, and the /64 of an IPv6 one: a home or a phone gets
 * a whole /64 and may change the rest of the address at every request.
 */
export function networkOf(address: string): string {
  const mapped = /^::ffff:(\d+\.\d+\.\d+\.\d+)$/i.exec(address);
  if (mapped) return mapped[1]!;
  if (isIP(address) !== 6) return address;
  const [head = "", tail] = address.split("%")[0]!.split("::");
  const groups = (part: string) => (part === "" ? [] : part.split(":"));
  const start = groups(head);
  const end = groups(tail ?? "");
  // An IPv4 written at the end takes the place of two groups.
  const missing = 8 - start.length - end.length - (address.includes(".") ? 1 : 0);
  const all = [...start, ...Array<string>(Math.max(missing, 0)).fill("0"), ...end];
  return `${all.slice(0, 4).map((g) => parseInt(g, 16).toString(16)).join(":")}::/64`;
}
