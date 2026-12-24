import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { DUEL_RULES, seasonOf, simulateDuel, type DuelStats } from "../src/modules/duels/duel.service.js";

const side = (over: Partial<DuelStats>): DuelStats => ({
  playerId: 1, name: "A", level: 10, vocation: "knight", health: 200, attack: 40, defense: 10, element: "physical", protects: {}, ...over,
});
/** Always the middle of the spread and never a critical hit. */
const steady = (max: number) => (max === 100 ? 99 : 15);

describe("duel fight", () => {
  it("lets the lower level strike first and the stronger side win", () => {
    const fight = simulateDuel(side({ playerId: 1, level: 12, attack: 60 }), side({ playerId: 2, level: 10, attack: 20 }), steady);
    expect(fight.turns[0]!.by).toBe(2);
    expect(fight.turns.map((t) => t.by).slice(0, 4)).toEqual([2, 1, 2, 1]);
    expect(fight.winner).toBe(1);
    expect(fight.healthLeft[1]).toBe(0);
    // Each hit: attack less half the other side's defense.
    expect(fight.turns[1]!.damage).toBe(60 - 5);
  });

  it("softens the element of the weapon with what the gear protects from", () => {
    const target = side({ playerId: 2, level: 10, defense: 0, health: 5_000, protects: { fire: 0.2, ice: -0.2 } });
    const hit = (element: string) => simulateDuel(side({ level: 9, attack: 100, element }), target, steady).turns[0]!.damage;
    expect([hit("physical"), hit("fire"), hit("ice")]).toEqual([100, 95, 105]);
  });

  it("ends in a draw when both keep the same share of health after the last turn", () => {
    const fight = simulateDuel(side({ playerId: 1, health: 10_000 }), side({ playerId: 2, health: 10_000 }), steady);
    expect(fight.turns).toHaveLength(DUEL_RULES.maxTurns);
    expect(fight.winner).toBeNull();
  });

  it("counts a critical hit as one and a half", () => {
    const fight = simulateDuel(side({ playerId: 1 }), side({ playerId: 2, level: 11 }), (max) => (max === 100 ? 0 : 15));
    expect(fight.turns[0]).toMatchObject({ by: 1, crit: true, damage: Math.round(35 * 1.5) });
  });
});

describe("duel season", () => {
  it("is the calendar month in Brasília time", () => {
    // 1 January 2027, 01:00 UTC is still 31 December in Brasília.
    const s = seasonOf(Date.UTC(2027, 0, 1, 1, 0));
    expect(s.key).toBe("2026-12");
    expect(s.from.toISOString()).toBe("2026-12-01T03:00:00.000Z");
    expect(s.to.toISOString()).toBe("2027-01-01T03:00:00.000Z");
    expect(() => seasonOf(0, "2026-13")).toThrow();
  });
});

describe("ranked duels", () => {
  let app: FastifyInstance;
  afterEach(async () => app?.close());

  async function character(email: string, name: string) {
    const reg = await app.inject({ method: "POST", url: "/auth/register", payload: { email, password: "senha123", name } });
    const token = reg.json().token as string;
    const created = await app.inject({
      method: "POST", url: "/players", headers: { authorization: `Bearer ${token}` }, payload: { name, vocationId: 1 },
    });
    return { token, playerId: created.json().id as number };
  }

  it("fights on the server, saves the duel, pays the winner and keeps the season table", async () => {
    const now = Date.UTC(2026, 11, 18, 15, 0);
    const built = await buildTestApp({ startLevel: 10, clock: () => now, duelRoll: steady });
    app = built.app;
    const a = await character("duel-a@example.com", "Ana");
    const b = await character("duel-b@example.com", "Bia");
    const goldBefore = await built.gold.grant(a.playerId, 0, "raid", null);

    const result = await built.duels.fight(a.playerId, b.playerId);
    expect(result.challenger.name).toBe("Ana");
    expect(result.turns.length).toBeGreaterThan(0);
    expect(built.duelRepo.duels).toHaveLength(1);
    const saved = built.duelRepo.duels[0]!;
    expect(saved.attackerId).toBe(a.playerId);
    expect(saved.winner).toBe(result.winner);
    if (result.winnerId === a.playerId) expect(result.goldBalance).toBe(goldBefore + DUEL_RULES.winGold);

    const table = await app.inject({ method: "GET", url: "/duels" });
    expect(table.statusCode).toBe(200);
    expect(table.json().season).toBe("2026-12");
    const points = table.json().items.map((l: { points: number }) => l.points).sort();
    expect(points).toEqual(result.winner === null ? [1, 1] : [0, 3]);

    const mine = await app.inject({ method: "GET", url: `/players/${a.playerId}/duels`, headers: { authorization: `Bearer ${a.token}` } });
    expect(mine.statusCode).toBe(200);
    expect(mine.json().duelsLeftToday).toBe(DUEL_RULES.dailyLimit - 1);
    expect(mine.json().history[0].opponentName).toBe("Bia");
    const other = await app.inject({ method: "GET", url: `/players/${a.playerId}/duels`, headers: { authorization: `Bearer ${b.token}` } });
    expect(other.statusCode).toBe(403);
  });

  it("stops a pair after the daily limit and refuses characters of different level ranges", async () => {
    const now = Date.UTC(2026, 11, 18, 15, 0);
    const built = await buildTestApp({ startLevel: 10, clock: () => now, duelRoll: steady });
    app = built.app;
    const a = await character("pair-a@example.com", "Caio");
    const b = await character("pair-b@example.com", "Davi");
    for (let i = 0; i < DUEL_RULES.samePairDaily; i++) await built.duels.fight(a.playerId, b.playerId);
    await expect(built.duels.fight(b.playerId, a.playerId)).rejects.toMatchObject({ code: "DUEL_PAIR_LIMIT" });

    const c = await character("pair-c@example.com", "Eva");
    const hero = built.playerRepo.players.find((p) => p.id === c.playerId)!;
    hero.level = 30;
    await expect(built.duels.fight(a.playerId, c.playerId)).rejects.toMatchObject({ code: "DUEL_LEVEL_RANGE" });
  });
});
