import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { GEM_RULES } from "../src/modules/gems/gem.service.js";
import { DAILY_BOSS_RULES } from "../src/modules/daily-boss/daily-boss.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

describe("daily boss", () => {
  it("picks a stage the character can enter and pays its bonus once a day", async () => {
    let now = Date.UTC(2026, 11, 18, 15);
    ({ app } = await buildTestApp({ clock: () => now, dailyBoss: true }));
    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "chefe@example.com", password: "senha123", name: "Fabio", character: { name: "Caçador", vocation: "Knight" } },
    });
    const token = reg.json().token as string;
    const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;

    const today = (await app.inject({ method: "GET", url: `/players/${playerId}/daily-boss`, headers: auth(token) })).json();
    // At level 1 only the dark forest is open, so it is the boss of the day.
    expect(today).toMatchObject({ day: "2026-12-18", bonusGems: DAILY_BOSS_RULES.bonusGems, claimed: false,
      stage: { id: "dark_forest", title: "Floresta Sombria", levelRequired: 1 } });

    const clear = async () => {
      const run = await app.inject({ method: "POST", url: `/players/${playerId}/stages/dark_forest/start`, headers: auth(token), payload: {} });
      now += 300_000;
      return (await app.inject({ method: "POST", url: `/players/${playerId}/stages/dark_forest/runs`, headers: auth(token),
        payload: { runId: run.json().runId, cleared: true, kills: 0 } })).json();
    };
    const first = await clear();
    expect(first.dailyBossGems).toBe(DAILY_BOSS_RULES.bonusGems);
    expect(first.gems.gained).toBe(GEM_RULES.stageClear + GEM_RULES.firstClear + DAILY_BOSS_RULES.bonusGems);
    const second = await clear();
    expect(second.dailyBossGems).toBe(0);
    expect((await app.inject({ method: "GET", url: `/players/${playerId}/daily-boss`, headers: auth(token) })).json().claimed).toBe(true);

    // The next day pays again.
    now += 24 * 3_600_000;
    expect((await clear()).dailyBossGems).toBe(DAILY_BOSS_RULES.bonusGems);
  });
});
