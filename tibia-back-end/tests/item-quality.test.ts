import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import type { ContentItem } from "../src/modules/content/content.repository.js";
import { canHaveQuality, lootLuck, QUALITY_RULES, qualityOdds, qualityOf, RARITIES, rollQuality, type Quality } from "../src/modules/inventory/item-quality.js";

const item = (extra: Partial<ContentItem>): ContentItem => ({
  name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 10, sell: 3, desc: "", dust: 5, ...extra,
} as ContentItem);
const blade = item({ attack: 100 });

/** Walks through the rolls of the rarity: the share of each that really comes out. */
function spread(luck: number) {
  const counts = Object.fromEntries(RARITIES.map((r) => [r, 0]));
  let total = 0;
  rollQuality(blade, luck, (max) => ((total = Math.max(total, max)), 0));
  for (let i = 0; i < total; i += 10) {
    let first = true;
    const quality = rollQuality(blade, luck, () => (first ? ((first = false), i) : 0));
    counts[quality?.rarity ?? "common"]! += 1;
  }
  return Object.fromEntries(Object.entries(counts).map(([r, n]) => [r, n / (total / 10)]));
}

describe("quality of a piece", () => {
  it("is common most of the time and legendary one time in a hundred", () => {
    const odds = spread(lootLuck(0, false));
    expect(odds.common).toBeCloseTo(0.6);
    expect(odds.uncommon).toBeCloseTo(0.25);
    expect(odds.rare).toBeCloseTo(0.1);
    expect(odds.epic).toBeCloseTo(0.04);
    expect(odds.legendary).toBeCloseTo(0.01);
  });

  it("is better from bosses and in danger", () => {
    const boss = spread(lootLuck(0, true));
    const deadly = spread(lootLuck(5, true));
    expect(boss.legendary).toBeGreaterThan(0.02);
    expect(deadly.legendary).toBeGreaterThan(boss.legendary!);
    expect(deadly.common).toBeLessThan(boss.common!);
    // What the player is told is what is rolled.
    for (const [rarity, chance] of Object.entries(qualityOdds(lootLuck(5, true)))) expect(deadly[rarity]).toBeCloseTo(chance);
  });

  it("adds a share of the item's numbers, always more in a better rarity", () => {
    for (const base of [1, 3, 9, 100]) {
      const worst = (rarity: string) => qualityOf(item({ attack: base }), rarity, () => 0)!.attack;
      expect([worst("uncommon"), worst("rare"), worst("epic"), worst("legendary")]).toEqual(
        [...new Set([worst("uncommon"), worst("rare"), worst("epic"), worst("legendary")])].sort((a, b) => a - b));
    }
    const best = qualityOf(blade, "legendary", (max) => max - 1);
    expect(best).toEqual({ rarity: "legendary", attack: QUALITY_RULES.bonusPercent.legendary[1], defense: 0 });
    expect(qualityOf(item({ armor: 10 }), "epic", () => 0)).toEqual({ rarity: "epic", attack: 0, defense: 3 });
    expect(qualityOf(blade, "common", () => 0)).toBeUndefined();
  });

  it("is only for equipment with a number to improve", () => {
    expect(canHaveQuality(blade)).toBe(true);
    expect(canHaveQuality(item({ slot: "ring" }))).toBe(false);
    expect(canHaveQuality(item({ slot: "ammo", attack: 9, stack: 100 }))).toBe(false);
    expect(canHaveQuality(item({ slot: "", type: "material" }))).toBe(false);
    expect(rollQuality(undefined, 5, () => 0)).toBeUndefined();
  });
});

describe("a piece on the server", () => {
  let app: FastifyInstance;
  afterEach(async () => app?.close());
  const legendary: Quality = { rarity: "legendary", attack: 4, defense: 0 };
  const auth = (token: string) => ({ authorization: `Bearer ${token}` });

  async function setup() {
    const content = new InMemoryContentRepository({
      version: 1, items: [["blade", item({ attack: 10 })], ["axe", item({ attack: 12 })]], merchants: [],
    });
    const services = await buildTestApp({ startLevel: 10, content });
    app = services.app;
    async function player(name: string) {
      const reg = await app.inject({ method: "POST", url: "/auth/register",
        payload: { email: `${name}@x.com`, password: "senha123", name, character: { name, vocation: "Knight" } } });
      const token = reg.json().token as string;
      const id = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
      const post = async (path: string, payload: object = {}) =>
        (await app.inject({ method: "POST", url: `/players/${id}/${path}`, headers: auth(token), payload })).json();
      services.itemsRepo.byPlayer.set(id, {
        slots: 20, bag: [{ id: "blade", qty: 1, quality: legendary }, { id: "blade", qty: 1 }], equipment: { weapon: "axe" }, ammo: 0,
      });
      return { id, post };
    }
    return { services, one: await player("Primeira"), two: await player("Segundo") };
  }

  it("keeps its quality while it is worn, taken off and swapped", async () => {
    const { services, one } = await setup();
    const worn = await one.post("items/equip", { index: 0 });
    expect(worn.equipment_quality).toEqual({ weapon: legendary });
    expect(worn.bag).toEqual([{ id: "axe", qty: 1 }, { id: "blade", qty: 1 }]);
    const strong = (await services.duels.statsOf(one.id)).attack;
    const swapped = await one.post("items/equip", { index: 1 });
    expect(swapped.equipment_quality).toEqual({});
    expect(swapped.bag[1]).toEqual({ id: "blade", qty: 1, quality: legendary });
    expect((await services.duels.statsOf(one.id)).attack).toBe(strong - legendary.attack);
    await one.post("items/equip", { index: 1 });
    expect((await one.post("items/unequip", { slot: "weapon" })).bag.at(-1)).toEqual({ id: "blade", qty: 1, quality: legendary });
  });

  it("goes to the market and to its buyer as it is, and back when taken off sale", async () => {
    const { one, two } = await setup();
    const sale = await one.post("market", { item: "blade", quantity: 1, price: 10, index: 0 });
    expect(sale.listing.quality).toEqual(legendary);
    expect(sale.items.bag).toEqual([{ id: "blade", qty: 1 }]);
    const back = await one.post(`market/${sale.listing.id}/cancel`);
    expect(back.items.bag[1].quality).toEqual(legendary);
    const again = await one.post("market", { item: "blade", quantity: 1, price: 10, index: 1 });
    expect((await two.post(`market/${again.listing.id}/buy`)).items.bag.at(-1).quality).toEqual(legendary);
  });

  it("is sold only when it is the one chosen", async () => {
    const { one } = await setup();
    expect((await one.post("shop/sell", { item: "axe", quantity: 1, index: 0 })).error).toBe("ITEM_NOT_IN_BAG");
    // Without a place in the bag (an older game), the ordinary one goes first.
    expect((await one.post("shop/sell", { item: "blade", quantity: 1 })).items.bag).toEqual([{ id: "blade", qty: 1, quality: legendary }]);
    expect((await one.post("shop/sell", { item: "blade", quantity: 1, index: 0 })).items.bag).toEqual([]);
  });
});
