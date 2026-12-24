import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import WebSocket from "ws";
import { networkOf } from "../src/shared/http/client-address.js";
import { DAY_MS } from "../src/shared/game-day.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const HOME = "9.9.9.9";
const OFFICE = "7.7.7.7";

async function setup() {
  let now = Date.UTC(2026, 11, 18, 18, 0);
  const t = await buildTestApp({ clock: () => now, trustProxy: true });
  app = t.app;
  const send = async (address: string, method: "GET" | "POST" | "DELETE", url: string, token?: string, payload?: object) => {
    const res = await app.inject({ method, url, payload, headers: { "cf-connecting-ip": address, origin: "https://jogo.example", ...(token && { authorization: `Bearer ${token}` }) } });
    return { status: res.statusCode, body: res.json(), headers: res.headers };
  };
  const signUp = async (address: string, name: string) => {
    const email = `${name.toLowerCase()}@example.com`;
    const { body } = await send(address, "POST", "/auth/register", undefined, { email, password: "senha123", character: { name, vocation: "Knight" } });
    await send(address, "GET", "/players", body.token);
    return { token: body.token as string, userId: body.user.userId as number, playerId: body.player.id as number, email };
  };
  const login = (address: string, email: string) => send(address, "POST", "/auth/login", undefined, { email, password: "senha123" });
  const gm = await signUp(OFFICE, "Mestre");
  const account = t.users.users.find((u) => u.id === gm.userId)!;
  account.isGm = true;
  t.playerRepo.gmAccounts.add(account.accountId!);
  const ban = (order: object, token = gm.token) => send(OFFICE, "POST", "/gm/bans", token, { character: "Ana", days: 7, reason: "Trapaça", ...order });
  return { ...t, send, signUp, login, gm, ban, wait: (ms: number) => { now += ms; } };
}

describe("bans", () => {
  it("shuts the account out at once and lets it back when the time is over", async () => {
    const t = await setup();
    const ana = await t.signUp(HOME, "Ana");
    expect((await t.ban({ character: " ana " })).status).toBe(201);
    expect((await t.send(HOME, "GET", "/players", ana.token)).body.error).toBe("BANNED");
    expect((await t.login(HOME, ana.email)).body.error).toBe("BANNED");
    // Only the account: whoever else plays from the same place still can.
    await t.signUp(HOME, "Bia");
    t.wait(7 * DAY_MS + 1);
    expect((await t.login(HOME, ana.email)).status).toBe(200);
  });

  it("closes the network it plays from, for a month at most", async () => {
    const t = await setup();
    const ana = await t.signUp(HOME, "Ana");
    const banned = await t.ban({ days: 365, closeAddress: true });
    expect(new Date(banned.body.addressUntil).getTime() - new Date(banned.body.until).getTime()).toBe(-335 * DAY_MS);
    const refused = await t.send(HOME, "GET", "/servers");
    expect([refused.status, refused.body.error]).toEqual([403, "ADDRESS_BANNED"]);
    // Without it the browser would only say the server didn't answer.
    expect(refused.headers["access-control-allow-origin"]).toBeTruthy();
    expect((await t.send(HOME, "GET", "/health")).status).toBe(200);
    expect((await t.send(OFFICE, "GET", "/servers")).status).toBe(200);
    t.wait(30 * DAY_MS + 1);
    expect((await t.send(HOME, "GET", "/servers")).status).toBe(200);
    expect((await t.login(HOME, ana.email)).body.error).toBe("BANNED");
  });

  it("are listed without the address, and lifted", async () => {
    const t = await setup();
    const ana = await t.signUp(HOME, "Ana");
    await t.ban({ closeAddress: true });
    const list = await t.send(OFFICE, "GET", "/gm/bans", t.gm.token);
    expect(list.body.items).toMatchObject([{ userId: ana.userId, characters: ["Ana"], reason: "Trapaça" }]);
    expect(JSON.stringify(list.body)).not.toContain(HOME);
    expect((await t.send(OFFICE, "DELETE", `/gm/bans/${ana.userId}`, t.gm.token)).status).toBe(200);
    expect((await t.login(HOME, ana.email)).status).toBe(200);
    expect((await t.send(OFFICE, "DELETE", `/gm/bans/${ana.userId}`, t.gm.token)).body.error).toBe("BAN_NOT_FOUND");
  });

  it("are only for a GM, and never against one or against their own network", async () => {
    const t = await setup();
    const ana = await t.signUp(HOME, "Ana");
    expect((await t.ban({ character: "Mestre" }, ana.token)).status).toBe(403);
    expect((await t.send(HOME, "GET", "/gm/bans", ana.token)).status).toBe(403);
    expect((await t.send(HOME, "DELETE", "/gm/bans/1", ana.token)).status).toBe(403);
    expect((await t.ban({ character: "Mestre" })).body.error).toBe("GM_NOT_BANNABLE");
    expect((await t.ban({ character: "Ninguem" })).body.error).toBe("CHARACTER_NOT_FOUND");
    await t.signUp(OFFICE, "Vizinho");
    expect((await t.ban({ character: "Vizinho", closeAddress: true })).body.error).toBe("ADDRESS_IS_YOURS");
    expect((await t.send(OFFICE, "GET", "/servers")).status).toBe(200);
    expect((await t.ban({ character: "Vizinho" })).status).toBe(201);
  });

  it("takes who is online out of the world", async () => {
    const t = await setup();
    const ana = await t.signUp("127.0.0.1", "Ana");
    const address = await app.listen({ port: 0, host: "127.0.0.1" });
    const ws = new WebSocket(`${address.replace("http", "ws")}/ws`);
    const inbox: { t: string; code?: string }[] = [];
    const welcome = new Promise<void>((r) => ws.on("message", (raw) => { inbox.push(JSON.parse(raw.toString())); if (inbox.at(-1)!.t === "welcome") r(); }));
    const closed = new Promise<number>((r) => ws.on("close", r));
    ws.on("open", () => ws.send(JSON.stringify({ t: "hello", token: ana.token, playerId: ana.playerId })));
    await welcome;
    await t.ban({});
    expect(await closed).toBe(4003);
    expect(inbox.find((m) => m.t === "error")?.code).toBe("BANNED");
  });
});

describe("the network of an address", () => {
  it("is the whole block a home gets in IPv6", () => {
    expect(networkOf("9.9.9.9")).toBe("9.9.9.9");
    expect(networkOf("::ffff:9.9.9.9")).toBe("9.9.9.9");
    expect(networkOf("2804:14D:5c::1")).toBe("2804:14d:5c:0::/64");
    expect(networkOf("2804:14d:5c:0:abcd:1:2:3")).toBe("2804:14d:5c:0::/64");
    expect(networkOf("2804:14d:5c:1:abcd:1:2:3")).toBe("2804:14d:5c:1::/64");
    expect(networkOf("64:ff9b::9.9.9.9")).toBe("64:ff9b:0:0::/64");
    expect(networkOf("::1")).toBe("0:0:0:0::/64");
  });

  it("counts as one for the attempts to sign in", async () => {
    ({ app } = await buildTestApp({ authRateLimit: 3, trustProxy: true }));
    const attempt = (address: string) => app.inject({
      method: "POST", url: "/auth/login", payload: { email: "ninguem@example.com", password: "chute123" }, headers: { "cf-connecting-ip": address },
    });
    for (let i = 1; i <= 3; i++) expect((await attempt(`2804:14d:5c:1::${i}`)).statusCode).toBe(401);
    expect((await attempt("2804:14d:5c:1::9")).statusCode).toBe(429);
    expect((await attempt("2804:14d:5c:2::9")).statusCode).toBe(401);
  });
});
