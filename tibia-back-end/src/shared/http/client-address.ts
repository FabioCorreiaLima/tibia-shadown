import { BlockList, isIP } from "node:net";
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

const INTERNAL = new BlockList();
for (const [net, bits] of [["10.0.0.0", 8], ["127.0.0.0", 8], ["172.16.0.0", 12], ["192.168.0.0", 16], ["100.64.0.0", 10]] as const) INTERNAL.addSubnet(net, bits, "ipv4");
INTERNAL.addSubnet("fc00::", 7, "ipv6");

/**
 * An address of the hosting's own network or of this computer, never a
 * player's: seeing one means the proxy in front isn't telling who is asking.
 */
export function isInternal(network: string): boolean {
  // This computer's own (::1). As a range it would take every IPv4 address too.
  if (network === "0:0:0:0::/64") return true;
  const address = network.split("/")[0]!;
  return INTERNAL.check(address, isIP(address) === 6 ? "ipv6" : "ipv4");
}
