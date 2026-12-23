import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import WebSocket from "ws";
import { buildTestApp } from "./helpers.js";
import type { InMemoryUserRepository } from "../src/modules/auth/user.memory-repository.js";
import type { PlayerService } from "../src/modules/players/player.service.js";
import type { InMemoryGuildRepository } from "../src/modules/guilds/guild.memory-repository.js";
import { TOWN_LAYOUT } from "../src/realtime/town-map.js";

const SPAWN = { x: TOWN_LAYOUT.spawn[0], y: TOWN_LAYOUT.spawn[1] };

let app: FastifyInstance;
let guilds: InMemoryGuildRepository;
let users: InMemoryUserRepository;
let players: PlayerService;
let base = "";
let now = 1_000_000;
const clock = () => now;
const sockets: WebSocket[] = [];

afterEach(async () => {
  for (const s of sockets.splice(0)) s.terminate();
  await app?.close();
});

async function start() {
  // 15:00 in Brasília, outside every timed event: the server ticks by itself and
  // would start an invasion in the middle of a test.
  now = Date.UTC(2026, 11, 18, 18, 0);
  ({ app, guildRepo: guilds, users, players } = await buildTestApp({ clock }));
  const address = await app.listen({ port: 0, host: "127.0.0.1" });
  base = address.replace("http", "ws");
}

async function character(email: string, name: string) {
  const reg = await app.inject({ method: "POST", url: "/auth/register", payload: { email, password: "senha123", name } });
  const token = reg.json().token as string;
  const created = await app.inject({
    method: "POST", url: "/players", headers: { authorization: `Bearer ${token}` }, payload: { name, vocationId: 1 },
  });
  return { token, playerId: created.json().id as number };
}

/** A socket that keeps every message so a test can wait for the one it needs. */
function client() {
  const ws = new WebSocket(`${base}/ws`);
  sockets.push(ws);
  const inbox: any[] = [];
  const waiters: { match: (m: any) => boolean; resolve: (m: any) => void }[] = [];
  let closed: { code: number } | null = null;
  ws.on("message", (raw) => {
    const m = JSON.parse(raw.toString());
    const i = waiters.findIndex((w) => w.match(m));
    if (i >= 0) waiters.splice(i, 1)[0]!.resolve(m);
    else inbox.push(m);
  });
  const closedP = new Promise<{ code: number }>((r) => ws.on("close", (code) => r((closed = { code }))));
  const opened = new Promise<void>((r) => ws.on("open", () => r()));
  return {
    ws,
    opened,
    send: async (m: unknown) => {
      await opened;
      ws.send(JSON.stringify(m));
    },
    next: (t: string, extra: (m: any) => boolean = () => true) =>
      new Promise<any>((resolve, reject) => {
        const match = (m: any) => m.t === t && extra(m);
        const i = inbox.findIndex(match);
        if (i >= 0) return resolve(inbox.splice(i, 1)[0]);
        waiters.push({ match, resolve });
        setTimeout(() => reject(new Error(`no ${t} message`)), 2000);
      }),
    closed: () => closedP,
    get closedNow() { return closed; },
  };
}

async function online(email: string, name: string, guild?: { id: number; name: string }) {
  const c = await character(email, name);
  if (guild) guilds.add(c.playerId, guild.id, guild.name);
  const sock = client();
  await sock.send({ t: "hello", token: c.token, playerId: c.playerId });
  const welcome = await sock.next("welcome");
  return { ...c, sock, welcome };
}

describe("online world", () => {
  it("puts out who was banned while online", async () => {
    await start();
    const rules = app.gameWorld.rules as { sessionCheckMs: number };
    const usual = rules.sessionCheckMs;
    rules.sessionCheckMs = 30;
    try {
      const a = await online("ban@example.com", "Rui");
      users.users.find((u) => u.email === "ban@example.com")!.isActive = false;
      now += 60_000;
      expect((await a.sock.closed()).code).toBe(4003);
    } finally {
      rules.sessionCheckMs = usual;
    }
  });

  it("a refused trip leaves the character free for a duel, at the level earned in town", async () => {
    await start();
    const a = await online("recusa1@example.com", "Lia");
    const b = await online("recusa2@example.com", "Teo");
    await b.sock.send({ t: "portal_countdown", stageId: "catedral_profanada" });
    await a.sock.next("portal_countdown");
    await b.sock.send({ t: "enter_stage", stageId: "catedral_profanada", danger: 0 });
    await b.sock.next("error");
    await a.sock.next("portal_cancel");
    await a.sock.send({ t: "duel_invite", to: b.playerId });
    expect((await b.sock.next("duel_invited")).from).toBe(a.playerId);

    await players.grantExperience(a.playerId, 5);
    const sessions = (app.gameWorld as unknown as { sessions: Map<number, { level: number }> }).sessions;
    expect(sessions.get(a.playerId)!.level).toBe(2);
  });

  it("runs a world invasion: the server checks each hit and pays the helpers when it ends", async () => {
    await start();
    // Join first: an invasion that starts before the socket is in town sends its
    // raid_start to nobody.
    const a = await online("raid@example.com", "Rui");
    // 21:30 in Brasília: inside the night invasion window, which ends at 22:00.
    now = Date.UTC(2026, 11, 19, 0, 30);
    app.gameWorld.tick();
    expect((await a.sock.next("raid_start")).count).toBeGreaterThan(0);
    const state = await a.sock.next("raid_state", (m) => m.active);
    const near = state.invaders
      .map((i: any) => ({ ...i, d: Math.hypot(i.x - SPAWN.x, i.y - SPAWN.y) }))
      .sort((x: any, y: any) => x.d - y.d)[0];
    expect(near.d).toBeLessThanOrEqual(400);

    // An unknown invader and hits faster than allowed change nothing.
    await a.sock.send({ t: "raid_hit", id: 999_999 });
    for (let i = 0; i < 5; i++) await a.sock.send({ t: "raid_hit", id: near.id });
    const hurt = await a.sock.next("raid_state", (m) => m.invaders.some((i: any) => i.id === near.id && i.hp < i.max));
    await new Promise((r) => setTimeout(r, 50));
    const hp = hurt.invaders.find((i: any) => i.id === near.id).hp;
    expect(hp).toBeGreaterThanOrEqual(near.max - 3 * 12);

    // The window closes with invaders standing: no gems, but gold for the help.
    now = Date.UTC(2026, 11, 19, 1, 0);
    app.gameWorld.tick();
    expect((await a.sock.next("raid_end")).won).toBe(false);
    const reward = await a.sock.next("raid_reward");
    expect(reward).toMatchObject({ gold: 60, gems: 0 });
    expect(reward.goldBalance).toBeGreaterThanOrEqual(60);
    // The fight spends a use of what they wear; this character wears nothing.
    expect(reward.gear).toMatchObject({ broken: [], endedEnchantments: [] });
  });

  it("runs a ranked duel: invite, answer, a fight on the server and the result for both", async () => {
    await start();
    const a = await online("duel1@example.com", "Lia");
    const b = await online("duel2@example.com", "Teo");
    const c = await online("duel3@example.com", "Ivo");

    await a.sock.send({ t: "duel_invite", to: b.playerId });
    const invited = await b.sock.next("duel_invited");
    expect(invited).toMatchObject({ from: a.playerId, name: "Lia" });
    expect((await a.sock.next("duel_sent")).to).toBe(b.playerId);

    // Only the invited character can answer, and only the open invite.
    await c.sock.send({ t: "duel_answer", from: a.playerId, accept: true });
    expect((await c.sock.next("error")).code).toBe("DUEL_EXPIRED");

    await b.sock.send({ t: "duel_answer", from: a.playerId, accept: true });
    const [ra, rb] = await Promise.all([a.sock.next("duel_result"), b.sock.next("duel_result")]);
    expect(ra.duel.id).toBe(rb.duel.id);
    expect(ra.duel.challenger.id).toBe(a.playerId);
    expect(ra.duel.opponent.id).toBe(b.playerId);
    expect((await c.sock.next("system")).text).toContain("duelo ranqueado");

    // A no reaches the challenger; an unanswered invite runs out.
    await b.sock.send({ t: "duel_invite", to: a.playerId });
    await a.sock.next("duel_invited");
    await a.sock.send({ t: "duel_answer", from: b.playerId, accept: false });
    expect((await b.sock.next("duel_declined")).reason).toBe("declined");

    await a.sock.send({ t: "duel_invite", to: c.playerId });
    await c.sock.next("duel_invited");
    now += 21_000;
    expect((await a.sock.next("duel_declined")).reason).toBe("expired");
    expect((await c.sock.next("duel_cancel")).from).toBe(a.playerId);
  });

  it("shows a new outfit at once to everyone in town", async () => {
    await start();
    const a = await online("traje1@example.com", "Bela");
    const b = await online("traje2@example.com", "Gil");
    expect(a.welcome.you.outfit).toBe("");
    const bought = await app.inject({
      method: "POST", url: `/players/${a.playerId}/outfits/buy`,
      headers: { authorization: `Bearer ${a.token}` }, payload: { outfit: "safira" },
    });
    expect(bought.statusCode).toBe(200);
    expect(await b.sock.next("outfit")).toMatchObject({ id: a.playerId, outfit: "safira" });
    expect(await a.sock.next("outfit")).toMatchObject({ id: a.playerId, outfit: "safira" });
    // Someone who arrives later sees it in the list of players.
    const c = await online("traje3@example.com", "Ana");
    expect(c.welcome.players.find((p: any) => p.id === a.playerId).outfit).toBe("safira");
  });

  it("lets two players see each other move and chat in town", async () => {
    await start();
    const a = await online("a@example.com", "Aldo");
    expect(a.welcome.room).toBe("town");
    expect(a.welcome.you).toMatchObject({ name: "Aldo", ...SPAWN });

    const b = await online("b@example.com", "Bia");
    expect(b.welcome.players.map((p: any) => p.name)).toEqual(["Aldo"]);
    expect((await a.sock.next("joined")).player.name).toBe("Bia");

    now += 500;
    await a.sock.send({ t: "move", x: SPAWN.x + 16, y: SPAWN.y + 4, dir: "right", anim: "walk" });
    await new Promise((r) => setTimeout(r, 50));
    app.gameWorld.tick();
    const state = await b.sock.next("state", (m) => m.players.some((p: any) => p.x === SPAWN.x + 16));
    expect(state.players[0]).toMatchObject({ name: "Aldo", x: SPAWN.x + 16, y: SPAWN.y + 4, dir: "right", anim: "walk" });

    await b.sock.send({ t: "chat", text: "  Olá\u0007 pessoal!  " });
    const heard = await a.sock.next("chat");
    expect(heard).toMatchObject({ channel: "global", name: "Bia", text: "Olá pessoal!" });

    b.sock.ws.close();
    expect((await a.sock.next("left")).id).toBe(b.playerId);
    expect(await (await app.inject({ method: "GET", url: "/online" })).json()).toMatchObject({ online: 1 });
  });

  it("refuses a socket without a valid token or with someone else's character", async () => {
    await start();
    const a = await character("a@example.com", "Aldo");
    const b = await character("b@example.com", "Bia");

    const noHello = client();
    await noHello.send({ t: "move", x: 1, y: 1 });
    expect((await noHello.closed()).code).toBe(4001);

    const forged = client();
    await forged.send({ t: "hello", token: "eyJhbGciOiJIUzI1NiJ9.e30.forgedforgedforged", playerId: a.playerId });
    expect((await forged.closed()).code).toBe(4001);

    const stolen = client();
    await stolen.send({ t: "hello", token: a.token, playerId: b.playerId });
    expect((await stolen.next("error")).code).toBe("FORBIDDEN");
    expect((await stolen.closed()).code).toBe(4003);
  });

  it("sends a teleport back where it came from and keeps players inside the map", async () => {
    await start();
    const a = await online("a@example.com", "Aldo");
    now += 100;
    await a.sock.send({ t: "move", x: 1100, y: 200 });
    expect(await a.sock.next("correction")).toMatchObject(SPAWN);
    now += 100;
    await a.sock.send({ t: "move", x: -50, y: SPAWN.y });
    expect(await a.sock.next("correction")).toMatchObject(SPAWN);
  });

  it("measures stage time on the server and caps impossible results", async () => {
    await start();
    const a = await online("a@example.com", "Aldo");
    await a.sock.send({ t: "enter_stage", stageId: "poison_swamp" });
    expect((await a.sock.next("error")).code).toBe("LEVEL_TOO_LOW");

    await a.sock.send({ t: "enter_stage", stageId: "dark_forest" });
    await a.sock.next("stage_entered");
    now += 30_000;
    await a.sock.send({ t: "stage_result", cleared: true, kills: 99_999 });
    const quick = await a.sock.next("stage_recorded");
    expect(quick).toMatchObject({ cleared: false, timeSeconds: 30, kills: 180, score: 300 });
    expect(await a.sock.next("stage_left")).toMatchObject({ room: "town" });

    await a.sock.send({ t: "enter_stage", stageId: "dark_forest" });
    await a.sock.next("stage_entered");
    now += 300_000;
    await a.sock.send({ t: "stage_result", cleared: true, kills: 400 });
    expect(await a.sock.next("stage_recorded")).toMatchObject({ cleared: true, timeSeconds: 300, kills: 400, score: 4000,
      gemsGained: 25, gems: 55 });

    const progress = await app.inject({
      method: "GET", url: `/players/${a.playerId}/stages`, headers: { authorization: `Bearer ${a.token}` },
    });
    expect(progress.json().items[0]).toMatchObject({ stageId: "dark_forest", runs: 2, clears: 1 });
  });

  it("charges gems for a revive once per stage entry", async () => {
    await start();
    const a = await online("r@example.com", "Rui");
    await a.sock.send({ t: "revive" });
    expect((await a.sock.next("error")).code).toBe("NOT_IN_STAGE");
    await a.sock.send({ t: "enter_stage", stageId: "dark_forest" });
    await a.sock.next("stage_entered");
    await a.sock.send({ t: "revive" });
    expect(await a.sock.next("revived")).toEqual({ t: "revived", gems: 15, spent: 15 });
    await a.sock.send({ t: "revive" });
    expect((await a.sock.next("error")).code).toBe("REVIVE_USED");
  });

  it("does not let a player walk through the town's walls", async () => {
    await start();
    const a = await online("a@example.com", "Aldo");
    // The fountain block sits at 545..671 x 505..567, above the spawn point.
    now += 1_000;
    await a.sock.send({ t: "move", x: 608, y: 600 });
    now += 1_000;
    await a.sock.send({ t: "move", x: 608, y: 540 });
    expect(await a.sock.next("correction")).toMatchObject({ x: 608, y: 600 });
    // Stepping right through it in one move is refused too.
    now += 1_000;
    await a.sock.send({ t: "move", x: 608, y: 470 });
    expect(await a.sock.next("correction")).toMatchObject({ x: 608, y: 600 });
    // Going round it works.
    now += 1_000;
    await a.sock.send({ t: "move", x: 700, y: 600 });
    now += 1_000;
    await a.sock.send({ t: "move", x: 700, y: 480 });
    now += 1_000;
    await a.sock.send({ t: "move", x: 700, y: 470 });
    expect(a.sock.closedNow).toBeNull();
  });

  it("slows down chat spam and replaces an older connection of the same character", async () => {
    await start();
    const a = await online("a@example.com", "Aldo");
    for (let i = 0; i < 6; i++) await a.sock.send({ t: "chat", text: `oi ${i}` });
    expect((await a.sock.next("error")).code).toBe("CHAT_TOO_FAST");

    const second = client();
    await second.send({ t: "hello", token: a.token, playerId: a.playerId });
    await second.next("welcome");
    expect((await a.sock.next("error")).code).toBe("REPLACED");
    expect((await a.sock.closed()).code).toBe(4009);
  });

  it("shows the town who is about to go through the portal, and when they give up", async () => {
    await start();
    const a = await online("a@example.com", "Aldo");
    const b = await online("b@example.com", "Bia");
    await a.sock.next("joined");

    await b.sock.send({ t: "portal_countdown", stageId: "dark_forest" });
    const notice = await a.sock.next("portal_countdown");
    expect(notice).toMatchObject({ id: b.playerId, name: "Bia", stageId: "dark_forest", seconds: 3 });

    await b.sock.send({ t: "portal_cancel" });
    expect((await a.sock.next("portal_cancel")).id).toBe(b.playerId);

    // Only a few notices per window: the fourth one is dropped.
    for (let i = 0; i < 3; i++) await b.sock.send({ t: "portal_countdown", stageId: "dark_forest" });
    for (let i = 0; i < 2; i++) await a.sock.next("portal_countdown");
    await b.sock.send({ t: "chat", text: "pronto" });
    await a.sock.next("chat");
    await expect(a.sock.next("portal_countdown")).rejects.toThrow("no portal_countdown");
  });

  it("sends guild chat only to online members of the same guild", async () => {
    await start();
    const lobos = { id: 1, name: "Lobos" };
    const a = await online("a@example.com", "Aldo", lobos);
    expect((await a.sock.next("guild")).guild).toEqual({ name: "Lobos" });
    const b = await online("b@example.com", "Bia", lobos);
    expect((await b.sock.next("guild")).guild).toEqual({ name: "Lobos" });
    const c = await online("c@example.com", "Caio", { id: 2, name: "Corvos" });
    await c.sock.next("guild");
    const d = await online("d@example.com", "Duda");
    expect((await d.sock.next("guild")).guild).toBeNull();

    await b.sock.send({ t: "chat", channel: "guild", text: "só para os Lobos" });
    expect(await a.sock.next("chat")).toMatchObject({ channel: "guild", name: "Bia", text: "só para os Lobos" });
    expect(await b.sock.next("chat")).toMatchObject({ channel: "guild", text: "só para os Lobos" });

    await d.sock.send({ t: "chat", channel: "guild", text: "oi" });
    expect((await d.sock.next("error")).code).toBe("NO_GUILD");

    // The next chat that Caio and Duda hear is this global one, so neither heard the guild message.
    await a.sock.send({ t: "chat", text: "oi cidade" });
    expect(await c.sock.next("chat")).toMatchObject({ channel: "global", text: "oi cidade" });
    expect(await d.sock.next("chat")).toMatchObject({ channel: "global", text: "oi cidade" });
  });
});
