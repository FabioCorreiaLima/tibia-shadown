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
    ({ app } = await buildTestApp());
    const { token } = await register();
    const player = (await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "Maga", vocationId: 2 } })).json();

    const progress = await app.inject({
      method: "PATCH", url: `/players/${player.id}/progress`, headers: auth(token),
      payload: { level: 8, experience: 4200, healthMax: 230, health: 200, balance: 950 },
    });
    expect(progress.statusCode).toBe(200);
    expect(progress.json()).toMatchObject({ level: 8, experience: 4200, balance: 950 });

    const overMax = await app.inject({ method: "PATCH", url: `/players/${player.id}/progress`, headers: auth(token), payload: { health: 999 } });
    expect(overMax.statusCode).toBe(422);
    const unknownField = await app.inject({ method: "PATCH", url: `/players/${player.id}/progress`, headers: auth(token), payload: { isAdmin: true } });
    expect(unknownField.statusCode).toBe(400);

    expect((await app.inject({ method: "GET", url: `/players/${player.id}/state`, headers: auth(token) })).statusCode).toBe(204);
    const state = { current_class: "sorcerer", inventory: { bank_gold: 120 } };
    const put = await app.inject({ method: "PUT", url: `/players/${player.id}/state`, headers: auth(token), payload: { state } });
    expect(put.statusCode).toBe(200);
    const got = await app.inject({ method: "GET", url: `/players/${player.id}/state`, headers: auth(token) });
    expect(got.json().state).toEqual(state);
  });

  it("records stage runs and respects level gates", async () => {
    ({ app } = await buildTestApp());
    const { token } = await register();
    const player = (await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "Cacador", vocationId: 1 } })).json();
    const url = `/players/${player.id}/stages/dark_forest/runs`;

    await app.inject({ method: "POST", url, headers: auth(token), payload: { cleared: true, timeSeconds: 300, score: 1000, kills: 40 } });
    const second = await app.inject({ method: "POST", url, headers: auth(token), payload: { cleared: true, timeSeconds: 250, score: 800, kills: 35 } });
    expect(second.statusCode).toBe(201);
    expect(second.json()).toMatchObject({ runs: 2, clears: 2, bestTimeSeconds: 250, bestScore: 1000, totalKills: 75 });

    const locked = await app.inject({ method: "POST", url: `/players/${player.id}/stages/poison_swamp/runs`, headers: auth(token), payload: { cleared: false, timeSeconds: 10 } });
    expect(locked.statusCode).toBe(422);
    const list = await app.inject({ method: "GET", url: "/stages" });
    expect(list.json().items.map((s: { id: string }) => s.id)).toEqual(["dark_forest", "poison_swamp"]);
  });
});

describe("protection", () => {
  it("slows down repeated login attempts", async () => {
    ({ app } = await buildTestApp({ authRateLimit: 3 }));
    const attempt = () =>
      app.inject({ method: "POST", url: "/auth/login", payload: { email: "ninguem@example.com", password: "chute123" } });
    for (let i = 0; i < 3; i++) expect((await attempt()).statusCode).toBe(401);
    expect((await attempt()).statusCode).toBe(429);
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
