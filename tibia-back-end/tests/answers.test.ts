import { describe, expect, it } from "vitest";
import { CachedLootTableRepository } from "../src/modules/inventory/loot-table.cached-repository.js";
import type { StageCreature } from "../src/modules/inventory/loot-table.repository.js";
import { newSession, publicView } from "../src/realtime/session.js";
import { WORLD_RULES } from "../src/realtime/world-rules.js";
import { buildTestApp } from "./helpers.js";

describe("what the API answers", () => {
  it("refuses an unknown address like any other request", async () => {
    const { app } = await buildTestApp();
    const res = await app.inject({ method: "GET", url: "/nowhere" });
    expect(res.statusCode).toBe(404);
    expect(res.json()).toEqual({ error: "NOT_FOUND", message: "Not found" });
  });

  it("names the wrong field and why, and nothing of how it is checked", async () => {
    const { app } = await buildTestApp();
    const { issues } = (await app.inject({ method: "GET", url: "/market?itemId=abc" })).json();
    expect(issues).toEqual([{ path: ["itemId"], message: expect.any(String) }]);
  });

  it("doesn't tell what a lost hunt left behind", async () => {
    const t = await buildTestApp();
    const { token, player } = (await t.app.inject({ method: "POST", url: "/auth/register", payload: {
      email: "ana@example.com", password: "senha123", character: { name: "Ana", vocation: "Knight" } } })).json();
    const post = async (path: string, payload: object) => (await t.app.inject({
      method: "POST", url: `/players/${player.id}/stages/dark_forest/${path}`, headers: { authorization: `Bearer ${token}` }, payload })).json();
    const { runId } = await post("start", {});
    const ended = await post("runs", { runId, cleared: false, kills: 0 });
    expect(ended).toMatchObject({ run: { cleared: false }, loot: [] });
    expect(ended).not.toHaveProperty("plan");
  });

  it("sends positions without needless digits", () => {
    const player = { id: 1, accountId: 1, name: "Ana", level: 1 } as Parameters<typeof newSession>[0];
    const session = newSession(player, {} as Parameters<typeof newSession>[1], WORLD_RULES, 0);
    Object.assign(session, { x: 512.3333435058594, y: 99.96 });
    expect(publicView(session)).toMatchObject({ x: 512.3, y: 100 });
  });
});

describe("the monsters of the stages", () => {
  it("are read once for every stage, and again after a minute", async () => {
    let now = 0;
    let reads = 0;
    const wolf = { key: "wolf" } as StageCreature;
    const lists = new CachedLootTableRepository({ all: async () => { reads++; return new Map([["dark_forest", [wolf]]]); } }, () => now);
    expect(await lists.forStage("dark_forest")).toEqual([wolf]);
    expect(await lists.forStage("somewhere")).toEqual([]);
    expect(reads).toBe(1);
    now = 60_001;
    await lists.forStage("dark_forest");
    expect(reads).toBe(2);
  });
});
