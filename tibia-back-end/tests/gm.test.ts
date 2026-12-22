import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { GM_LEVEL } from "../src/modules/players/gm.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

async function setup() {
  let now = 9_000_000;
  const test = await buildTestApp({ clock: () => now });
  app = test.app;
  const signUp = async (email: string, name: string) => {
    const body = (await app.inject({ method: "POST", url: "/auth/register",
      payload: { email, password: "senha123", name, character: { name, vocation: "Knight" } } })).json();
    const call = (method: "GET" | "POST" | "PATCH", path: string, payload?: object) =>
      app.inject({ method, url: `/players${path}`, headers: { authorization: `Bearer ${body.token}` }, payload });
    return { player: body.player as { id: number; level: number; isGm?: boolean }, call };
  };
  return { ...test, signUp, wait: (ms: number) => { now += ms; } };
}

describe("GM", () => {
  it("opens every stage and danger level, and keeps the real level in the character's row", async () => {
    const t = await setup();
    const { player, call } = await t.signUp("mestre@example.com", "Mestre");
    expect(player.level).toBe(1);
    t.playerRepo.gmAccounts.add((await t.playerRepo.findById(player.id))!.accountId);
    expect((await call("GET", "")).json().items[0]).toMatchObject({ isGm: true, level: GM_LEVEL });
    const danger = (await call("GET", `/${player.id}/stages/danger`)).json();
    expect(danger.items.every((i: { unlocked: number }) => i.unlocked === danger.rules.maxLevel)).toBe(true);

    const started = await call("POST", `/${player.id}/stages/poison_swamp/start`, { danger: 5 });
    expect(started.statusCode).toBeLessThan(300);
    t.wait(300_000);
    const ended = await call("POST", `/${player.id}/stages/poison_swamp/runs`, { runId: started.json().runId, cleared: true, kills: 50 });
    expect(ended.json().experience.level).toBe(GM_LEVEL);

    const saved = await call("PATCH", `/${player.id}/progress`, { level: GM_LEVEL, experience: 0, health: 10 });
    expect(saved.statusCode).toBe(200);
    expect(await t.playerRepo.findById(player.id)).toMatchObject({ level: 1, experience: 0, health: 10 });
  });

  it("changes nothing for everyone else", async () => {
    const t = await setup();
    const { player, call } = await t.signUp("ana@example.com", "Ana");
    expect(player.level).toBe(1);
    expect(player.isGm).toBeUndefined();
    expect((await call("POST", `/${player.id}/stages/poison_swamp/start`, { danger: 0 })).statusCode).toBe(422);
    // Asking for it does not make anyone a GM.
    expect((await call("PATCH", `/${player.id}/progress`, { isGm: true })).statusCode).toBeGreaterThanOrEqual(400);
  });
});
