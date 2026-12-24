import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { LOYALTY_RULES, loyaltyLevel } from "../src/modules/loyalty/loyalty.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

describe("loyalty", () => {
  it("raises a level every 7 days played, up to 10", () => {
    expect([0, 6, 7, 20, 21, 69, 70, 500].map(loyaltyLevel)).toEqual([0, 0, 1, 2, 3, 9, 10, 10]);
    expect(LOYALTY_RULES.titles).toHaveLength(LOYALTY_RULES.maxLevel + 1);
  });

  it("counts each day played once for the account and gives more experience in the stages", async () => {
    let now = Date.UTC(2026, 11, 18, 15, 0);
    const built = await buildTestApp({ clock: () => now });
    app = built.app;
    const res = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "fiel@example.com", password: "senha123", name: "Fabio", character: { name: "Fiel", vocation: "Knight" } },
    });
    const token = res.json().token as string;
    const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    const accountId = built.playerRepo.players.find((p) => p.id === playerId)!.accountId;

    const fresh = await app.inject({ method: "GET", url: `/players/${playerId}/loyalty`, headers: auth(token) });
    expect(fresh.statusCode).toBe(200);
    expect(fresh.json()).toMatchObject({ days: 0, level: 0, title: "Recém-chegado", experienceBonusPercent: 0, nextLevelAt: 7, playedToday: false });

    // 20 days already played, and today's run is the 21st: loyalty level 3.
    for (let d = 1; d <= 20; d++) await built.loyaltyRepo.markDay(accountId, `2026-11-${String(d).padStart(2, "0")}`);
    const base = `/players/${playerId}/stages/dark_forest`;
    const play = async () => {
      const run = await app.inject({ method: "POST", url: `${base}/start`, headers: auth(token), payload: {} });
      now += 300_000;
      return app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId: run.json().runId, cleared: true, kills: 80 } });
    };
    const done = await play();
    expect(done.statusCode).toBe(201);
    // 80 kills × 0.225 = 18 experience, 3% more: 18.54, so 19.
    expect(done.json().run.experienceGained).toBe(19);
    await play();

    const after = await app.inject({ method: "GET", url: `/players/${playerId}/loyalty`, headers: auth(token) });
    expect(after.json()).toMatchObject({ days: 21, level: 3, title: "Amigo da cidade", experienceBonusPercent: 3, nextLevelAt: 28, nextTitle: "Morador", playedToday: true });
  });
});
