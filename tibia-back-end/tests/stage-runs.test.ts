import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { settleRun } from "../src/modules/stages/stage-run.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
let now = 0;
afterEach(async () => app?.close());

async function start(options: Parameters<typeof buildTestApp>[0] = {}) {
  now = Date.UTC(2026, 11, 18, 18, 0);
  const t = await buildTestApp({ clock: () => now, ...options });
  app = t.app;
  const { token, user } = (await app.inject({ method: "POST", url: "/auth/register", payload: { email: "a@example.com", password: "senha123" } })).json();
  const headers = { authorization: `Bearer ${token}` };
  const { id } = (await app.inject({ method: "POST", url: "/players", headers, payload: { name: "Corredor", vocationId: 1 } })).json();
  const post = async (path: string, payload: object) => {
    const res = await app.inject({ method: "POST", url: `/players/${id}/stages/dark_forest/${path}`, headers, payload });
    return { status: res.statusCode, body: res.json() };
  };
  return { ...t, id: id as number, accountId: user.accountId as number, headers, post };
}

describe("stage runs", () => {
  it("stop earning after the time a real hunt can take", () => {
    const hour = settleRun(3_600_000, true, 1_000_000);
    expect(hour).toMatchObject({ timeSeconds: 3_600, kills: 3_600, score: 7_000, cleared: true });
    expect(settleRun(600_000, true, 1_000_000)).toMatchObject({ kills: hour.kills, score: hour.score });
  });

  it("can be won in half the time at double speed, with no more to earn", () => {
    expect(settleRun(150_000, true, 800)).toMatchObject({ cleared: true, kills: 800 });
    expect(settleRun(140_000, true, 800).cleared).toBe(false);
    expect(settleRun(300_000, true, 1_000_000).kills).toBe(3_600);
  });

  it("are one and the same for the online world and the HTTP routes", async () => {
    const t = await start();
    const online = await t.stages.enterOnline(t.accountId, t.id, "dark_forest");
    // The arena asks for its run on loading, already inside the stage.
    expect((await t.post("start", {})).body.runId).toBe(online.runId);
    now += 310_000;
    await t.stages.finishRun(t.accountId, t.id, "dark_forest", online.runId, { cleared: true, kills: 10, fortune: 0, monsters: {} });
    const again = await t.post("runs", { runId: online.runId, cleared: true, kills: 10 });
    expect(again).toMatchObject({ status: 409, body: { error: "RUN_NOT_OPEN" } });
    // With that one over, asking again opens another.
    expect((await t.post("start", {})).body.runId).not.toBe(online.runId);
  });

  it("show the same drops when the character walks out and in again", async () => {
    const t = await start();
    const first = await t.stages.enterOnline(t.accountId, t.id, "dark_forest");
    await t.stages.leaveRun(t.id, first.runId);
    const second = await t.stages.enterOnline(t.accountId, t.id, "dark_forest");
    expect(second.loot).toEqual(first.loot);
    now += 310_000;
    await t.stages.finishRun(t.accountId, t.id, "dark_forest", second.runId, { cleared: true, kills: 1_000, fortune: 0, monsters: {} });
    expect((await t.stages.enterOnline(t.accountId, t.id, "dark_forest")).loot).not.toBe(first.loot);
  });

  it("stay open, with nothing paid, when one part of the end fails", async () => {
    const t = await start();
    const { runId } = (await t.post("start", {})).body;
    now += 310_000;
    const grant = t.playerItems.grantLoot;
    t.playerItems.grantLoot = async () => { throw new Error("the last step failed"); };
    const goldBefore = await t.gold.balance(t.id);
    expect((await t.post("runs", { runId, cleared: true, kills: 50 })).status).toBe(500);
    expect(await t.gold.balance(t.id)).toEqual(goldBefore);
    t.playerItems.grantLoot = grant;
    expect((await t.post("runs", { runId, cleared: true, kills: 50 })).body).toMatchObject({ runs: 1, clears: 1 });
  });

  it("pay the extra experience of the creature of the day where it lives", async () => {
    const plain = await start();
    const normal = (await plain.post("start", {})).body.runId;
    now += 100_000;
    const without = (await plain.post("runs", { runId: normal, cleared: false, kills: 100 })).body.run.experienceGained;
    const family = (await app.inject({ method: "GET", url: "/daily-creature" })).json().creature.family;
    await app.close();

    const home = await start({ stageFamily: family });
    const run = (await home.post("start", {})).body.runId;
    now += 100_000;
    expect((await home.post("runs", { runId: run, cleared: false, kills: 100 })).body.run.experienceGained).toBe(without * 2);
  });

  it("ignore a level or an experience older than the server's", async () => {
    const t = await start();
    await t.players.grantExperience(t.id, 500);
    const before = await t.players.load(t.id);
    const res = await app.inject({ method: "PATCH", url: `/players/${t.id}/progress`, headers: t.headers,
      payload: { level: 1, health: 10, healthMax: before.healthMax, mana: 5, manaMax: before.manaMax, experience: 0, currentLocationId: null } });
    expect(res.statusCode).toBe(200);
    expect(res.json()).toMatchObject({ level: before.level, experience: before.experience, health: 10, mana: 5 });
  });
});
