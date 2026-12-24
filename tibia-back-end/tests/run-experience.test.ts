import { readFile } from "node:fs/promises";
import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { applyExperience, EXPERIENCE_RULES, runExperience } from "../src/modules/stages/run-experience.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

describe("the highest level", () => {
  it("is enough to wear every item of the game", async () => {
    const { items } = JSON.parse(await readFile(new URL("../../items/data/items.json", import.meta.url), "utf8")) as { items: Record<string, { level: number }> };
    expect(Math.max(...Object.values(items).map((i) => i.level))).toBe(EXPERIENCE_RULES.maxLevel);
  });
});

describe("experience from runs", () => {
  it("levels up with the game's rule and carries what is left over", () => {
    // Level 1 needs 5, level 2 needs 10: 17 experience is level 3 with 2 left.
    expect(applyExperience(1, 0, 17)).toEqual({ level: 3, experience: 2, levelsGained: 2 });
    expect(applyExperience(4, 3, 0)).toEqual({ level: 4, experience: 3, levelsGained: 0 });
    expect(applyExperience(EXPERIENCE_RULES.maxLevel, 0, 1_000_000).level).toBe(EXPERIENCE_RULES.maxLevel);
    expect(runExperience(200, 1, 0, 0.25)).toBe(45);
    expect(runExperience(200, 41, 0, 0.25)).toBe(90);
    expect(runExperience(200, 121, 0, 0.25)).toBe(180);
    expect(runExperience(200, 1, 2, 0.25)).toBe(68);
    expect(runExperience(-5, 130, 0, 0.25)).toBe(0);
  });

  it("gives the character experience on the server when a run ends", async () => {
    let now = 5_000_000;
    ({ app } = await buildTestApp({ clock: () => now }));
    const res = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "xp@example.com", password: "senha123", name: "Fabio", character: { name: "Treinado", vocation: "Knight" } },
    });
    const token = res.json().token as string;
    const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    const base = `/players/${playerId}/stages/dark_forest`;
    const run = await app.inject({ method: "POST", url: `${base}/start`, headers: auth(token), payload: {} });
    now += 300_000;
    const done = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId: run.json().runId, cleared: true, kills: 80 } });
    expect(done.statusCode).toBe(201);
    // 80 kills × 0.225 = 18 experience: level 1 → 3 with 3 left.
    expect(done.json().experience).toEqual({ gained: 18, level: 3, experience: 3, levelsGained: 2 });
    expect(done.json().run.experienceGained).toBe(18);
    const player = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0];
    expect([player.level, player.experience]).toEqual([3, 3]);
    // The game still can't raise them by itself.
    const cheat = await app.inject({ method: "PATCH", url: `/players/${playerId}/progress`, headers: auth(token), payload: { level: 9 } });
    expect(cheat.statusCode).toBe(422);
  });
});
