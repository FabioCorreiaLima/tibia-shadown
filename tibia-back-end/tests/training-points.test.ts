import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { nextCost, runPoints, skillPercent, SKILL_RULES, stepsOf } from "../src/modules/skills/skill-rules.js";
import { signUp } from "./sign-up.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

describe("training points", () => {
  it("costs more at each step, and the whole way takes months of hunts", () => {
    expect([10, 11, 59].map(nextCost)).toEqual([10, 15, 255]);
    expect([nextCost(60), nextCost(500)]).toEqual([null, null]);
    expect([stepsOf(3), stepsOf(10), stepsOf(900)]).toEqual([0, 0, 50]);
    expect([skillPercent("attack", 11), skillPercent("attack", 60), skillPercent("defense", 60)]).toEqual([0.5, 25, 15]);
    let total = 0;
    for (let value = SKILL_RULES.start; nextCost(value) !== null; value++) total += nextCost(value)!;
    expect(2 * total / runPoints(800, true, 0)).toBeGreaterThan(400);
  });

  it("pays for the monsters, the win and the danger", () => {
    expect([runPoints(800, true, 0), runPoints(800, false, 0), runPoints(800, true, 10), runPoints(39, false, 0)]).toEqual([30, 20, 60, 0]);
  });

  it("spends the points on attack and defense, never more than there are", async () => {
    const built = await buildTestApp();
    ({ app } = built);
    const { id, call } = await signUp(app, "Treinada");
    const train = async (skill: string) => call("POST", "/skills/train", { skill });
    expect((await train("attack")).json().error).toBe("NOT_ENOUGH_TRAINING");
    expect((await train("magic")).statusCode).toBe(400);

    await built.skillRepo.add(id, 26);
    const before = (await built.duels.statsOf(id)).attack;
    expect((await train("attack")).json()).toMatchObject({ points: 16, skills: [{ skill: "attack", step: 1, percent: 0.5, nextPercent: 1, cost: 15 }, { skill: "defense", step: 0 }] });
    expect((await train("attack")).json().points).toBe(1);
    expect((await train("defense")).json().error).toBe("NOT_ENOUGH_TRAINING");
    expect((await call("GET", "/skills")).json()).toMatchObject({ points: 1, skills: [{ step: 2 }, { step: 0, percent: 0 }] });

    const player = built.playerRepo.players.find((p) => p.id === id)!;
    player.skillAttack = 60;
    await built.skillRepo.add(id, 1_000);
    expect((await train("attack")).json().error).toBe("SKILL_MAX");
    expect((await built.duels.statsOf(id)).attack).toBe(Math.round(before * 1.25));
  });

  it("comes with a hunt", async () => {
    let now = 5_000_000;
    const built = await buildTestApp({ clock: () => now });
    ({ app } = built);
    const { call } = await signUp(app, "Cacadora");
    const { runId } = (await call("POST", "/stages/dark_forest/start", {})).json();
    now += 300_000;
    const run = (await call("POST", "/stages/dark_forest/runs", { runId, cleared: true, kills: 800, fortune: 0, monsters: {} })).json();
    expect(run.training).toEqual({ gained: 30, points: 30 });
    expect((await call("GET", "/skills")).json().points).toBe(30);
  });
});
