import { readFileSync } from "node:fs";
import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { BANK_RULES, dailyInterest } from "../src/modules/bank/bank.service.js";
import { CHEST_RULES, chestItems, keyOfStage } from "../src/modules/chests/chest-rules.js";
import { canHaveQuality } from "../src/modules/inventory/item-quality.js";
import { EXPERIENCE_RULES } from "../src/modules/stages/run-experience.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import type { ContentItem } from "../src/modules/content/content.repository.js";
import type { RaidPay } from "../src/realtime/game-world.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const { items } = JSON.parse(readFileSync(new URL("../../items/data/items.json", import.meta.url), "utf8")) as { items: Record<string, ContentItem> };
const DAY = 86_400_000;

async function setup(options: { chestRoll?: (max: number) => number } = {}) {
  let now = Date.parse("2026-12-10T15:00:00Z");
  const test = await buildTestApp({
    ...options, clock: () => now, lootRoll: () => 0,
    content: new InMemoryContentRepository({ version: 1, items: Object.entries(items) as never, merchants: [] }),
  });
  app = test.app;
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email: "banco@example.com", password: "senha123", name: "Fabio", character: { name: "Poupador", vocation: "Knight" } },
  });
  const headers = { authorization: `Bearer ${reg.json().token}` };
  const id = (await app.inject({ method: "GET", url: "/players", headers })).json().items[0].id as number;
  const start = await test.gold.balance(id);
  await test.gold.grant(id, 50_000 - start, "from_save", "test");
  const get = async () => (await app.inject({ method: "GET", url: `/players/${id}/bank`, headers })).json();
  const post = async (path: string, payload: object) => (await app.inject({ method: "POST", url: `/players/${id}/${path}`, headers, payload })).json();
  return { ...test, id, get, post, pass: (ms: number) => { now += ms; } };
}

describe("bank", () => {
  it("moves gold in and out and never more than there is", async () => {
    const { get, post } = await setup();
    expect(await get()).toMatchObject({ bank: 0, gold: 50_000, interest: 0 });
    expect(await post("bank/deposit", { amount: 10_000 })).toMatchObject({ bank: 10_000, gold: 40_000, next: { amount: 100 } });
    expect(await post("bank/withdraw", { amount: 4_000 })).toMatchObject({ bank: 6_000, gold: 44_000 });
    expect((await post("bank/withdraw", { amount: 6_001 })).error).toBe("NOT_ENOUGH_IN_BANK");
    expect((await post("bank/deposit", { amount: 44_001 })).error).toBe("NOT_ENOUGH_GOLD");
    for (const amount of [0, -5, 1.5]) expect((await post("bank/deposit", { amount })).error).toBe("VALIDATION");
    expect(await get()).toMatchObject({ bank: 6_000, gold: 44_000 });
  });

  it("earns interest once for each day that turns, up to a month away", async () => {
    const { get, post, pass } = await setup();
    await post("bank/deposit", { amount: 10_000 });
    expect((await get()).interest).toBe(0);
    pass(DAY);
    expect(await get()).toMatchObject({ interest: 100, bank: 10_100 });
    expect(await get()).toMatchObject({ interest: 0, bank: 10_100 });
    pass(2 * DAY);
    // The second day also earns on the first day's interest.
    expect(await get()).toMatchObject({ interest: 101 + 102, bank: 10_303 });
    await post("bank/withdraw", { amount: 10_303 });
    await post("bank/deposit", { amount: 100 });
    pass(400 * DAY);
    expect((await get()).interest).toBe(BANK_RULES.maxDays);
    expect(dailyInterest(99)).toBe(0);
    expect(dailyInterest(10_000_000)).toBe(BANK_RULES.dailyMax);
  });
});

describe("invasion", () => {
  it("pays and wears the gear once, even if the server restarts and runs it again", async () => {
    const { id, gold, wearRepo } = await setup();
    const { raidPay } = (app.gameWorld as unknown as { deps: { raidPay: RaidPay } }).deps;
    expect(await raidPay(id, 100, 2, "raid:x")).toMatchObject({ goldBalance: 50_100 });
    const worn = await wearRepo.list(id);
    expect(worn.length).toBeGreaterThan(0);
    expect(await raidPay(id, 100, 2, "raid:x")).toBeNull();
    expect(await wearRepo.list(id)).toEqual(worn);
    expect(await gold.balance(id)).toBe(50_100);
  });
});

describe("chests", () => {
  it("hold equipment of every vocation, whoever opens them, with odds that add up", () => {
    for (const chest of Object.values(CHEST_RULES.chests)) {
      expect(items[chest.key]?.type).toBe("key");
      expect(Object.values(chest.rarities).reduce((a, b) => a + b, 0)).toBe(100);
      expect(chest.itemLevels[1]).toBeLessThanOrEqual(EXPERIENCE_RULES.maxLevel);
      const inside = chestItems(items, chest).map((id) => items[id]!);
      for (const vocation of ["knight", "paladin", "sorcerer", "druid"]) {
        expect(inside.some((i) => i.vocations.includes(vocation)), `${chest.key} ${vocation}`).toBe(true);
      }
    }
    expect([1, 19, 20, 39, 40, 59, 60, 89, 90, 119, 120].map((level) => keyOfStage(level).id))
      .toEqual(["madeira", "madeira", "ferro", "ferro", "bronze", "bronze", "prata", "prata", "ouro", "ouro", "platina"].map((name) => `chave_de_${name}`));
  });

  it("hold every piece of equipment, each in the one chest of its level", () => {
    const inside = Object.values(CHEST_RULES.chests).flatMap((chest) => chestItems(items, chest));
    expect(new Set(inside).size).toBe(inside.length);
    expect(inside.length).toBe(Object.values(items).filter(canHaveQuality).length);
  });

  it("are worth about the same to a boss in the three highest, so none is a gold machine", () => {
    const worth = ["silver", "gold", "platinum"].map((key) => {
      const chest = CHEST_RULES.chests[key]!;
      const inside = chestItems(items, chest);
      return chest.keyChance / 100 * inside.reduce((sum, id) => sum + items[id]!.sell, 0) / inside.length;
    });
    expect(Math.max(...worth)).toBeLessThan(Math.min(...worth) * 1.5);
  });

  it("give what a beginner can only sell, up to the highest items", () => {
    const levels = chestItems(items, CHEST_RULES.chests.platinum!).map((id) => items[id]!.level);
    expect(Math.max(...levels)).toBe(EXPERIENCE_RULES.maxLevel);
  });

  it("spend a key and give gold, dust and an item; a full bag keeps the key", async () => {
    const { id, post, itemsRepo, gold, dustRepo } = await setup({ chestRoll: (max) => max - 1 });
    expect((await post("chests/open", { chest: "gold" })).error).toBe("NO_KEY");
    expect((await post("chests/open", { chest: "constructor" })).error).toBe("CHEST_NOT_FOUND");
    itemsRepo.byPlayer.set(id, { slots: 20, bag: [{ id: "chave_de_ouro", qty: 2 }], equipment: {}, ammo: 0 });
    const opened = await post("chests/open", { chest: "gold" });
    expect(opened).toMatchObject({ found: { gold: 2000, dust: 400 }, gold: 52_000, dust: 400 });
    expect(opened.found.quality.rarity).toBe("legendary");
    expect(opened.items.bag).toEqual([{ id: "chave_de_ouro", qty: 1 }, { id: opened.found.item, qty: 1, quality: opened.found.quality }]);

    const full = { slots: 1, bag: [{ id: "chave_de_ouro", qty: 2 }], equipment: {}, ammo: 0 };
    itemsRepo.byPlayer.set(id, structuredClone(full));
    expect((await post("chests/open", { chest: "gold" })).error).toBe("BAG_FULL");
    expect((await itemsRepo.load(id)).bag).toEqual(full.bag);
    expect([await gold.balance(id), await dustRepo.balance(id)]).toEqual([52_000, 400]);
  });

  it("drop nothing when the bag changed since the player saw it", async () => {
    const { id, post, itemsRepo } = await setup();
    itemsRepo.byPlayer.set(id, { slots: 20, bag: [{ id: "chave_de_ouro", qty: 2 }], equipment: {}, ammo: 0 });
    expect((await post("items/discard", { index: 0, item: "espada_basica", quantity: 1 })).error).toBe("ITEM_NOT_IN_BAG");
    expect((await itemsRepo.load(id)).bag).toEqual([{ id: "chave_de_ouro", qty: 2 }]);
    expect((await post("items/discard", { index: 0, item: "chave_de_ouro", quantity: 1 })).items.bag).toEqual([{ id: "chave_de_ouro", qty: 1 }]);
  });

  it("get their keys from the bosses, likelier with danger", async () => {
    const { playerItems } = await setup();
    const stage = { id: "x", levelRequired: 65 };
    expect((await playerItems.rollLoot(stage)).boss).toContainEqual({ id: "chave_de_prata", qty: 1 });
    expect((await playerItems.possibleLoot(stage)).boss.key).toEqual({ id: "chave_de_prata", chance: 0.3 });
    expect([keyOfStage(120).chance, keyOfStage(120, 5).chance]).toEqual([0.04, 0.08]);
  });
});
