import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { GOLD_RULES } from "../src/modules/gold/gold.service.js";
import { DANGER_RULES, highestOpen } from "../src/modules/stages/danger-rules.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

async function newCharacter(email: string) {
  const res = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email, password: "senha123", name: "Fabio", character: { name: email.split("@")[0]!.replace(/[^a-z]/g, "").padEnd(4, "a"), vocation: "Knight" } },
  });
  expect(res.statusCode).toBe(201);
  const body = res.json();
  const players = await app.inject({ method: "GET", url: "/players", headers: auth(body.token) });
  return { token: body.token as string, playerId: players.json().items[0].id as number };
}

describe("stage danger levels", () => {
  it("keeps open what was cleared before the wins were asked for", () => {
    expect(highestOpen({ bestCleared: -1, wins: 0 })).toBe(0);
    expect(highestOpen({ bestCleared: 0, wins: DANGER_RULES.winsToOpen - 1 })).toBe(0);
    expect(highestOpen({ bestCleared: 0, wins: DANGER_RULES.winsToOpen })).toBe(1);
    expect(highestOpen({ bestCleared: 3, wins: 4 })).toBe(4);
    expect(highestOpen({ bestCleared: DANGER_RULES.maxLevel, wins: 50 })).toBe(DANGER_RULES.maxLevel);
  });

  it("opens after enough wins, then a level for each clear, which pays more gold", async () => {
    let now = 9_000_000;
    ({ app } = await buildTestApp({ clock: () => now }));
    const { token, playerId } = await newCharacter("perigo@example.com");
    const base = `/players/${playerId}/stages/dark_forest`;
    const levels = async () => (await app.inject({ method: "GET", url: `/players/${playerId}/stages/danger`, headers: auth(token) })).json();
    const start = (danger: number) => app.inject({ method: "POST", url: `${base}/start`, headers: auth(token), payload: { danger } });

    const before = await levels();
    expect(before.rules.maxLevel).toBe(DANGER_RULES.maxLevel);
    expect(before.items.find((i: { stageId: string }) => i.stageId === "dark_forest")).toEqual({ stageId: "dark_forest", bestCleared: -1, wins: 0, unlocked: 0 });
    const locked = await start(1);
    expect(locked.statusCode).toBe(422);
    expect(locked.json().error).toBe("DANGER_CLOSED");
    expect((await start(DANGER_RULES.maxLevel + 1)).statusCode).toBe(422);

    const clear = async (danger: number) => {
      const res = await start(danger);
      expect(res.statusCode).toBe(201);
      expect(res.json().danger).toBe(danger);
      now += 300_000;
      const done = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId: res.json().runId, cleared: true, kills: 10 } });
      expect(done.statusCode).toBe(201);
      return done.json().gold as { gained: number };
    };
    expect((await clear(0)).gained).toBe(10 * GOLD_RULES.perKill);
    for (let wins = 1; wins < DANGER_RULES.winsToOpen; wins++) {
      expect((await start(1)).statusCode).toBe(422);
      await clear(0);
      // Stamina comes back with time.
      now += 3_600_000;
    }
    expect((await levels()).items.find((i: { stageId: string }) => i.stageId === "dark_forest").unlocked).toBe(1);
    expect((await clear(1)).gained).toBe(Math.round(10 * GOLD_RULES.perKill * (1 + GOLD_RULES.dangerShare)));
    expect((await levels()).items.find((i: { stageId: string }) => i.stageId === "dark_forest")).toEqual({ stageId: "dark_forest", bestCleared: 1, wins: DANGER_RULES.winsToOpen + 1, unlocked: 2 });
    expect((await start(3)).json().error).toBe("DANGER_LOCKED");
    // A lost run at a level doesn't open the next one.
    const lost = await start(2);
    now += 60_000;
    await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId: lost.json().runId, cleared: false, kills: 3 } });
    expect((await levels()).items.find((i: { stageId: string }) => i.stageId === "dark_forest").unlocked).toBe(2);
  });
});
