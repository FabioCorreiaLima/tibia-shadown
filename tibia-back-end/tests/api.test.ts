import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

async function register(email = "fabio@example.com") {
  const res = await app.inject({
    method: "POST",
    url: "/auth/register",
    payload: { email, password: "senha123", name: "Fabio" },
  });
  expect(res.statusCode).toBe(201);
  return res.json() as { token: string; user: { accountId: number } };
}

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

describe("auth", () => {
  it("registers, logs in and reads the session", async () => {
    ({ app } = await buildTestApp());
    await register();
    const login = await app.inject({ method: "POST", url: "/auth/login", payload: { email: "FABIO@example.com", password: "senha123" } });
    expect(login.statusCode).toBe(200);
    const me = await app.inject({ method: "GET", url: "/auth/me", headers: auth(login.json().token) });
    expect(me.json().user.email).toBe("fabio@example.com");
  });

  it("refuses a wrong password, a repeated email and a missing token", async () => {
    ({ app } = await buildTestApp());
    await register();
    const wrong = await app.inject({ method: "POST", url: "/auth/login", payload: { email: "fabio@example.com", password: "errada1" } });
    expect(wrong.statusCode).toBe(401);
    const again = await app.inject({ method: "POST", url: "/auth/register", payload: { email: "fabio@example.com", password: "senha123", name: "F" + "abio" } });
    expect(again.statusCode).toBe(409);
    expect((await app.inject({ method: "GET", url: "/players" })).statusCode).toBe(401);
  });

  it("creates the account and the first character together", async () => {
    ({ app } = await buildTestApp());
    const signUp = (payload: object) => app.inject({ method: "POST", url: "/auth/register", payload });
    const res = await signUp({
      email: "nova@example.com", password: "senha123",
      character: { name: "Sir Fabio", vocation: "paladin" },
    });
    expect(res.statusCode).toBe(201);
    const body = res.json();
    expect(body.token).toBeTruthy();
    expect(body.player).toMatchObject({ name: "Sir Fabio", vocationId: 3, level: 1 });
    expect(body.user.name).toBe("Sir Fabio");

    const mine = await app.inject({ method: "GET", url: "/players", headers: { authorization: `Bearer ${body.token}` } });
    expect(mine.json().items).toHaveLength(1);

    // A taken name is refused before the account is made, so the e-mail stays free.
    const taken = await signUp({ email: "outra@example.com", password: "senha123", character: { name: "sir fabio", vocationId: 1 } });
    expect(taken.statusCode).toBe(409);
    const login = await app.inject({ method: "POST", url: "/auth/login", payload: { email: "outra@example.com", password: "senha123" } });
    expect(login.statusCode).toBe(401);

    expect((await signUp({ email: "x@example.com", password: "senha123", character: { name: "Xis Teste", vocation: "Bardo" } })).statusCode).toBe(404);
    expect((await signUp({ email: "y@example.com", password: "senha123", character: { name: "Y" , vocation: "Knight" } })).statusCode).toBe(400);
    expect((await signUp({ email: "z@example.com", password: "senha123", character: { name: "Zeta Teste" } })).statusCode).toBe(400);
    expect((await signUp({ email: "w@example.com", password: "senha123", admin: true })).statusCode).toBe(400);
  });

  it("blocks a banned account", async () => {
    const built = await buildTestApp();
    app = built.app;
    await register();
    built.users.users[0]!.banUntil = new Date(Date.now() + 60_000);
    const res = await app.inject({ method: "POST", url: "/auth/login", payload: { email: "fabio@example.com", password: "senha123" } });
    expect(res.statusCode).toBe(403);
  });
});

describe("players, saves and stages", () => {
  it("holds six characters per account", async () => {
    ({ app } = await buildTestApp());
    const { token } = await register();
    const create = (name: string) => app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name, vocationId: 1 } });
    for (const name of ["Primeiro", "Segundo", "Terceiro", "Quarto", "Quinto", "Sexto"]) expect((await create(name)).statusCode).toBe(201);
    const extra = await create("Setimo");
    expect(extra.statusCode).toBe(422);
    expect(extra.json().error).toBe("LIMIT_REACHED");
    const listed = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json();
    expect(listed.limit).toBe(6);
    expect(listed.items).toHaveLength(6);
  });

  it("creates a character with its bag and gear and keeps others out", async () => {
    const built = await buildTestApp();
    app = built.app;
    const { token } = await register();
    const created = await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "Sir Fabio", vocationId: 1 } });
    expect(created.statusCode).toBe(201);
    const player = created.json();
    expect(player).toMatchObject({ name: "Sir Fabio", level: 1, vocationName: "Knight" });
    expect(built.playerRepo.starterRowsFor).toEqual([player.id]);

    const taken = await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "sir fabio", vocationId: 1 } });
    expect(taken.statusCode).toBe(409);
    const badVocation = await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "Outro", vocationId: 99 } });
    expect(badVocation.statusCode).toBe(404);

    const other = await register("outro@example.com");
    const peek = await app.inject({ method: "GET", url: `/players/${player.id}`, headers: auth(other.token) });
    expect(peek.statusCode).toBe(403);
  });

  it("saves progress and the game's own save", async () => {
    const built = await buildTestApp();
    app = built.app;
    const { token } = await register();
    const player = (await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "Maga", vocationId: 2 } })).json();

    const progress = await app.inject({
      method: "PATCH", url: `/players/${player.id}/progress`, headers: auth(token),
      payload: { health: 90, mana: 0 },
    });
    expect(progress.statusCode).toBe(200);
    expect(progress.json()).toMatchObject({ level: 1, health: 90, mana: 0 });

    // Level, experience, gold, skills and maximums only grow on the server.
    for (const payload of [{ level: 8 }, { experience: 4200 }, { balance: 950 }, { healthMax: 999 }, { skillAttack: 50 }]) {
      const raised = await app.inject({ method: "PATCH", url: `/players/${player.id}/progress`, headers: auth(token), payload });
      expect(raised.statusCode).toBe(422);
      expect(raised.json().error).toBe("GRANTED_BY_SERVER");
    }

    const overMax = await app.inject({ method: "PATCH", url: `/players/${player.id}/progress`, headers: auth(token), payload: { health: 999 } });
    expect(overMax.statusCode).toBe(422);
    const unknownField = await app.inject({ method: "PATCH", url: `/players/${player.id}/progress`, headers: auth(token), payload: { isAdmin: true } });
    expect(unknownField.statusCode).toBe(400);

    // The save is put together from the tables: a new character already has one.
    const stateUrl = `/players/${player.id}/state`;
    const read = async () => (await app.inject({ method: "GET", url: stateUrl, headers: auth(token) })).json().state.player;
    const className = (await read()).current_class as string;
    expect((await read()).classes[className]).toEqual({ level: 1, xp: 0, unlocked: true, unlocked_spells: [], spent_talents: [] });
    const put = (spent: string[]) => app.inject({ method: "PUT", url: stateUrl, headers: auth(token), payload: { state: { player: {
      meta_upgrade_currency: 999, inventory: { bank_gold: 120 }, stats: { level: 80 },
      classes: { [className]: { level: 80, unlocked_spells: ["Exori"], spent_talents: spent } } } } } });
    // Level, gold and spells of a save are not taken; talents only as far as the real level pays for them.
    expect((await put(["vigor"])).statusCode).toBe(200);
    expect((await read()).classes[className]).toEqual({ level: 1, xp: 0, unlocked: true, unlocked_spells: [], spent_talents: [] });
    built.playerRepo.players.find((p) => p.id === player.id)!.level = 9;
    expect((await put(["vigor", "ghost", "weapon_mastery", "berserker"])).json().state.player.classes[className].spent_talents).toEqual(["vigor", "weapon_mastery"]);
    expect((await read()).classes[className].level).toBe(9);
    // A save that says nothing about talents leaves them alone; an empty list takes them back.
    await app.inject({ method: "PUT", url: stateUrl, headers: auth(token), payload: { state: {} } });
    expect((await read()).classes[className].spent_talents).toEqual(["vigor", "weapon_mastery"]);
    await put([]);
    expect((await read()).classes[className].spent_talents).toEqual([]);
  });

  it("times stage runs on the server and respects level gates", async () => {
    let now = 5_000_000;
    ({ app } = await buildTestApp({ clock: () => now }));
    const { token } = await register();
    const player = (await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "Cacador", vocationId: 1 } })).json();
    const base = `/players/${player.id}/stages/dark_forest`;
    const start = async () => (await app.inject({ method: "POST", url: `${base}/start`, headers: auth(token) })).json().runId as string;

    // A finished run without a started one is refused.
    const noTicket = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token),
      payload: { runId: "00000000-0000-4000-8000-000000000000", cleared: true, kills: 5 } });
    expect(noTicket.statusCode).toBe(409);

    // The game's own numbers for time, score, experience and gold are refused.
    let runId = await start();
    now += 20_000;
    const faked = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token),
      payload: { runId, cleared: true, kills: 9999, timeSeconds: 300, score: 99999, goldGained: 5000 } });
    expect(faked.statusCode).toBe(400);
    const quick = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId, cleared: true, kills: 9999 } });
    expect(quick.statusCode).toBe(201);
    expect(quick.json().run).toMatchObject({ cleared: false, timeSeconds: 20, kills: 240, score: 200, goldGained: 0 });

    // The same run can't be sent twice.
    const again = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId, cleared: true } });
    expect(again.statusCode).toBe(409);

    runId = await start();
    now += 300_000;
    const full = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId, cleared: true, kills: 40 } });
    expect(full.json()).toMatchObject({ runs: 2, clears: 1, bestTimeSeconds: 300, bestScore: 4000, totalKills: 280 });

    // Someone else's account can't finish this character's run.
    runId = await start();
    const other = await register("outro@example.com");
    const stolen = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(other.token), payload: { runId, cleared: true } });
    expect([403, 404, 409]).toContain(stolen.statusCode);

    const locked = await app.inject({ method: "POST", url: `/players/${player.id}/stages/poison_swamp/start`, headers: auth(token) });
    expect(locked.statusCode).toBe(422);
    const list = await app.inject({ method: "GET", url: "/stages" });
    expect(list.json().items.map((s: { id: string }) => s.id)).toEqual(["dark_forest", "poison_swamp"]);
  });
});

describe("protection", () => {
  it("lets the browser game save with PUT and PATCH (CORS preflight)", async () => {
    ({ app } = await buildTestApp());
    for (const method of ["PUT", "PATCH"]) {
      const res = await app.inject({
        method: "OPTIONS",
        url: "/players/1/state",
        headers: {
          origin: "https://tibia-shadown-jogo.onrender.com",
          "access-control-request-method": method,
          "access-control-request-headers": "authorization,content-type",
        },
      });
      expect(res.statusCode).toBeLessThan(300);
      expect(String(res.headers["access-control-allow-methods"])).toContain(method);
    }
  });

  it("slows down repeated login attempts", async () => {
    ({ app } = await buildTestApp({ authRateLimit: 3 }));
    const attempt = () =>
      app.inject({ method: "POST", url: "/auth/login", payload: { email: "ninguem@example.com", password: "chute123" } });
    for (let i = 0; i < 3; i++) expect((await attempt()).statusCode).toBe(401);
    expect((await attempt()).statusCode).toBe(429);
  });

  it("counts the attempts of the player behind the proxy, whatever address the request makes up", async () => {
    ({ app } = await buildTestApp({ authRateLimit: 3, trustProxy: true }));
    const attempt = (player: string, madeUp: string) => app.inject({
      method: "POST", url: "/auth/login", payload: { email: "ninguem@example.com", password: "chute123" },
      headers: { "cf-connecting-ip": player, "x-forwarded-for": madeUp },
    });
    for (let i = 0; i < 3; i++) expect((await attempt("9.9.9.9", `1.1.1.${i}`)).statusCode).toBe(401);
    expect((await attempt("9.9.9.9", "1.1.1.9")).statusCode).toBe(429);
    expect((await attempt("8.8.8.8", "1.1.1.9")).statusCode).toBe(401);
  });

  it("sends security headers and rejects forged tokens", async () => {
    ({ app } = await buildTestApp());
    const res = await app.inject({ method: "GET", url: "/stages" });
    expect(res.headers["x-content-type-options"]).toBe("nosniff");
    const forged = "eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIiwiYWNjb3VudElkIjoxfQ.";
    expect((await app.inject({ method: "GET", url: "/players", headers: auth(forged) })).statusCode).toBe(401);
  });

  it("refuses passwords that are too short and oversized saves", async () => {
    ({ app } = await buildTestApp());
    const weak = await app.inject({ method: "POST", url: "/auth/register", payload: { email: "a@example.com", password: "123", name: "Ana" } });
    expect(weak.statusCode).toBe(400);
    const { token } = await register();
    const player = (await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "Grande", vocationId: 1 } })).json();
    const huge = { blob: "x".repeat(300 * 1024) };
    const res = await app.inject({ method: "PUT", url: `/players/${player.id}/state`, headers: auth(token), payload: { state: huge } });
    expect([413]).toContain(res.statusCode);
  });
});
