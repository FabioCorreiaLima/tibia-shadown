import { readFileSync } from "node:fs";
import type { FastifyInstance } from "fastify";
import { afterEach, describe, expect, it } from "vitest";
import { CHEST_RULES, chestItems } from "../src/modules/chests/chest-rules.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import type { ContentItem } from "../src/modules/content/content.repository.js";
import { ROULETTE_RULES } from "../src/modules/roulette/roulette-rules.js";
import { indexAt } from "../src/shared/chance.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const { items } = JSON.parse(readFileSync(new URL("../../items/data/items.json", import.meta.url), "utf8")) as { items: Record<string, ContentItem> };
const DAY = 86_400_000;
const START = 100_000;

/** `roll` is what every spin draws, from 0 to 99. */
async function setup() {
  let now = Date.parse("2026-12-22T15:00:00Z");
  let roll = 0;
  const t = await buildTestApp({
    clock: () => now, rouletteRoll: () => roll,
    content: new InMemoryContentRepository({ version: 1, items: Object.entries(items) as never, merchants: [] }),
  });
  app = t.app;
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email: "sorte@example.com", password: "senha123", character: { name: "Sortudo", vocation: "Knight" } },
  });
  const headers = { authorization: `Bearer ${reg.json().token}` };
  const id = reg.json().player.id as number;
  await t.gold.grant(id, START - await t.gold.balance(id), "from_save", "test");
  const view = async () => (await app.inject({ method: "GET", url: `/players/${id}/roulette`, headers })).json();
  const spin = async (wheel = "simple") => (await app.inject({ method: "POST", url: `/players/${id}/roulette/spin`, headers, payload: { wheel } })).json();
  /** Makes the next spins stop at this slice. */
  const aim = (wheel: string, slice: number) => {
    roll = ROULETTE_RULES.wheels[wheel]!.prizes.slice(0, slice).reduce((sum, p) => sum + p.chance, 0);
  };
  return { ...t, id, view, spin, aim, pass: (ms: number) => { now += ms; } };
}

describe("roulette", () => {
  it("gives every prize of every wheel and takes its cost", async () => {
    const t = await setup();
    for (const [key, wheel] of Object.entries(ROULETTE_RULES.wheels)) {
      for (const [slice, rule] of wheel.prizes.entries()) {
        t.pass(DAY);
        t.aim(key, slice);
        const before = { gold: await t.gold.balance(t.id), gems: (await t.gemRepo.balance(t.id)), dust: await t.dustRepo.balance(t.id) };
        const shown = (await t.view()).wheels[key].prizes[slice];
        const won = await t.spin(key);
        expect(won).toMatchObject({ slice, prize: shown });
        expect(won.gold).toBe(before.gold - wheel.cost + (rule.kind === "gold" ? rule.amount : 0));
        if (rule.kind === "dust") expect(won.dust).toBe(before.dust + rule.amount);
        // The first gems of an account come with the welcome ones.
        if (rule.kind === "gems") expect(won.gems).toBe((before.gems || 30) + rule.amount);
        if (rule.kind === "experience") expect(won.experience.gained).toBe(won.prize.amount);
        if (rule.kind === "item") expect(JSON.stringify(won.items.bag)).toContain(rule.item);
        await t.gold.grant(t.id, START - won.gold, "from_save", null);
      }
    }
  });

  it("has ten spins a day, all wheels together", async () => {
    const t = await setup();
    for (let left = 9; left >= 0; left--) expect((await t.spin(left % 2 ? "simple" : "grand")).spinsLeft).toBe(left);
    const gold = await t.gold.balance(t.id);
    expect((await t.spin()).error).toBe("NO_SPINS_LEFT");
    expect(await t.gold.balance(t.id)).toBe(gold);
    expect((await t.view()).spinsLeft).toBe(0);
    t.pass(DAY);
    expect((await t.view()).spinsLeft).toBe(10);
  });

  it("changes nothing without the gold, without room or on a wheel that doesn't exist", async () => {
    const t = await setup();
    expect((await t.spin("constructor")).error).toBe("WHEEL_NOT_FOUND");
    // A full bag is refused even when the spin would give gold.
    const bag = (await t.itemsRepo.load(t.id)).bag;
    const full = Array.from({ length: 200 }, () => ({ id: "espada_basica", qty: 1 }));
    await t.itemsRepo.update(t.id, (it) => { it.bag = full; });
    expect((await t.spin()).error).toBe("BAG_FULL");
    await t.itemsRepo.update(t.id, (it) => { it.bag = bag; });
    await t.gold.spend(t.id, START - 199, "forge", null);
    expect((await t.spin()).error).toBe("NOT_ENOUGH_GOLD");
    expect(await t.gold.balance(t.id)).toBe(199);
    expect((await t.view()).spinsLeft).toBe(10);
  });

  it("costs more than everything it gives sells for", () => {
    const worth = (id: string): number => {
      const chest = Object.values(CHEST_RULES.chests).find((c) => c.key === id);
      if (!chest) return items[id]!.sell;
      const pool = chestItems(items, chest);
      return (chest.gold[0] + chest.gold[1]) / 2 + pool.reduce((sum, i) => sum + items[i]!.sell, 0) / pool.length;
    };
    for (const { cost, prizes } of Object.values(ROULETTE_RULES.wheels)) {
      expect(prizes.reduce((sum, p) => sum + p.chance, 0)).toBe(100);
      const back = prizes.reduce((sum, p) => sum + (p.chance / 100) * (p.kind === "gold" ? p.amount : p.kind === "item" ? p.amount * worth(p.item) : 0), 0);
      expect(back).toBeLessThan(cost * 0.75);
    }
  });

  it("falls in each prize as often as its chance says", () => {
    const hits = [0, 0, 0];
    for (let point = 0; point < 100; point++) hits[indexAt([25, 74, 1], point)]!++;
    expect(hits).toEqual([25, 74, 1]);
    expect(indexAt([25, 75], 100)).toBe(1);
  });
});
