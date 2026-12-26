import type { FastifyInstance } from "fastify";

type Method = "GET" | "POST" | "PUT" | "PATCH" | "DELETE";
interface WriteRoute { method: Method; url: string; body?: Record<string, unknown> }

const RUN = "00000000-0000-4000-8000-000000000000";
const EMAIL = "someone@example.com";
const own = (method: Method, path: string, body?: Record<string, unknown>): WriteRoute => ({ method, url: `/players/:id${path}`, body });

/** Every route that changes something, with a body of the right shape; hostile-inputs.test.ts fails when one is missing here. */
export const WRITE_ROUTES: WriteRoute[] = [
  { method: "POST", url: "/auth/register", body: { email: EMAIL, password: "senha123", name: "Someone" } },
  { method: "POST", url: "/auth/login", body: { email: EMAIL, password: "senha123" } },
  { method: "POST", url: "/auth/remember" },
  { method: "POST", url: "/auth/resume", body: { token: "t".repeat(43) } },
  { method: "POST", url: "/auth/forget", body: { token: "t".repeat(43) } },
  { method: "POST", url: "/auth/forgot-password", body: { email: EMAIL } },
  { method: "POST", url: "/auth/reset-password", body: { email: EMAIL, code: "123456", password: "senha123" } },
  { method: "POST", url: "/gm/bans", body: { character: "Ana", days: 7, reason: "Trapaça", closeAddress: true } },
  { method: "DELETE", url: "/gm/bans/:userId" },
  { method: "POST", url: "/players", body: { name: "Bia", vocationId: 1, sex: 0, townId: 1, serverId: 1 } },
  own("PATCH", "/progress", { level: 1, experience: 0, health: 1, healthMax: 1, mana: 1, manaMax: 1, magicLevel: 1, skillAttack: 1, skillDefense: 1, balance: 1, currentLocationId: 1 }),
  own("PUT", "/state", { state: {} }),
  own("POST", "/guild", { name: "Lobos", description: "Da noite" }),
  own("POST", "/guild/requests", { guildId: 1 }),
  own("DELETE", "/guild/requests"),
  own("POST", "/guild/requests/:requestId/accept"),
  own("POST", "/guild/requests/:requestId/reject"),
  own("POST", "/guild/leave"),
  own("POST", "/guild/members/:memberId/remove"),
  own("POST", "/daily-tasks/:key/claim"),
  own("POST", "/gold/daily"),
  own("POST", "/shop/buy", { merchant: "", item: "potion_health", quantity: 1 }),
  own("POST", "/shop/sell", { item: "potion_health", quantity: 1, index: 0 }),
  own("POST", "/stages/:stageId/start", { danger: 0 }),
  own("POST", "/stages/:stageId/runs", { runId: RUN, cleared: true, kills: 1, fortune: 0, monsters: { skeleton: 1 } }),
  own("POST", "/stages/:stageId/revive", { runId: RUN }),
  own("POST", "/chests/open", { chest: "wood" }),
  own("POST", "/feedback", { kind: "suggestion", message: "Mais fases" }),
  own("POST", "/bank/deposit", { amount: 1 }),
  own("POST", "/bank/withdraw", { amount: 1 }),
  own("POST", "/forge/dismantle", { index: 0, item: "potion_health", quantity: 1 }),
  own("POST", "/forge", { item: "potion_health" }),
  own("POST", "/forge/rarity", { item: "potion_health" }),
  own("POST", "/wear/repair", { item: "potion_health" }),
  own("POST", "/training/start", { stageId: "dark_forest" }),
  own("POST", "/training/claim"),
  own("POST", "/items/equip", { index: 0 }),
  own("POST", "/items/unequip", { slot: "weapon" }),
  own("POST", "/items/move", { from: 0, to: 1 }),
  own("POST", "/items/use", { index: 0 }),
  own("POST", "/items/lock", { index: 0, locked: true }),
  own("POST", "/items/discard", { index: 0, item: "potion_health", quantity: 1 }),
  own("POST", "/enchantments", { kind: "life" }),
  own("POST", "/roulette/spin", { wheel: "simple" }),
  own("POST", "/outfits/buy", { outfit: "adventurer" }),
  own("POST", "/outfits/wear", { outfit: "adventurer" }),
  own("POST", "/market", { item: "potion_health", quantity: 1, price: 2, index: 0, currency: "gold" }),
  own("POST", "/market/:listingId/buy"),
  own("POST", "/market/:listingId/cancel"),
  own("POST", "/gem-offers", { gems: 5, gold: 100 }),
  own("POST", "/gem-offers/:offerId/buy"),
  own("POST", "/gem-offers/:offerId/cancel"),
  own("POST", "/vip", { plan: "week" }),
  own("POST", "/gem-shop", { pack: "small" }),
  { method: "POST", url: "/payments/mercado-pago" },
  own("POST", "/bestiary/:monster/claim"),
  own("POST", "/skills/train", { skill: "attack" }),
  own("POST", "/loot-filter", { item: "potion_health", ignored: true }),
  own("POST", "/quests/:quest/claim"),
  own("POST", "/friends", { name: "Ana" }),
  own("POST", "/friends/:friendId/accept"),
  own("DELETE", "/friends/:friendId"),
  own("POST", "/friends/:friendId/messages", { text: "Oi" }),
];

const SEARCHES = [
  "/market?page=", "/market?pageSize=", "/market?itemId=", "/market?search=", "/market?type=", "/market?vocation=", "/ranking?bracket=", "/ranking?page=", "/guilds?search=", "/duels?season=",
];
const READS = ["/players/:x", "/players/:x/items", "/players/:x/town", "/players/:x/state", "/stages/:x/info"];

const HOSTILE_VALUES: unknown[] = [
  null, "", "\0", "a\0b", "\ud800", "constructor", "__proto__", -1, 0, 1.5, 2 ** 31, Number.MAX_SAFE_INTEGER, 2 ** 53, 1e308, "1", true, [], [1], {}, "x".repeat(300),
];
const HOSTILE_ADDRESSES = ["2147483648", "9007199254740991", "9223372036854775808", "0", "-1", "abc", "%00", "1.0", "1e3", "%201", "0x10", "constructor", "9999-99"];

/** The address with the character's id and something plausible in the other places. */
export const addressOf = (url: string, playerId: number, other = "1") =>
  url.replace("/:id", `/${playerId}`).replace(":stageId", "dark_forest").replace(/:\w+/g, other);

export async function send(app: FastifyInstance, method: Method, url: string, token?: string, body?: unknown) {
  return app.inject({
    method, url,
    headers: { ...(token && { authorization: `Bearer ${token}` }), ...(body !== undefined && { "content-type": "application/json" }) },
    payload: body === undefined ? undefined : JSON.stringify(body),
  });
}

/** Sends wrong values in every field and address; answers the requests that broke the server (5xx). */
export async function brokenByHostileInputs(app: FastifyInstance, token: string, playerId: number): Promise<string[]> {
  const requests: [Method, string, unknown?][] = [];
  for (const { method, url, body } of WRITE_ROUTES) {
    const address = addressOf(url, playerId);
    for (const value of HOSTILE_VALUES) {
      requests.push([method, address, value]);
      for (const field of Object.keys(body ?? {})) requests.push([method, address, { ...body, [field]: value }]);
    }
    if (/:(?!id)/.test(url)) for (const x of HOSTILE_ADDRESSES) requests.push([method, url.replace("/:id", `/${playerId}`).replace(/:\w+/, x), body]);
  }
  for (const x of HOSTILE_ADDRESSES) {
    for (const url of READS) requests.push(["GET", url.replace(":x", x)]);
    for (const search of SEARCHES) requests.push(["GET", search + x], ["GET", `${search}${x}&${search.split("?")[1]}b`]);
  }
  const broken: string[] = [];
  for (let i = 0; i < requests.length; i += 8) {
    await Promise.all(requests.slice(i, i + 8).map(async ([method, url, body]) => {
      const res = await send(app, method, url, token, body);
      if (res.statusCode >= 500) broken.push(`${res.statusCode} ${method} ${url} ${JSON.stringify(body)}`);
    }));
  }
  return broken;
}
