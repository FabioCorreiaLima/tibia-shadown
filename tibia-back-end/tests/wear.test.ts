import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { repairCost, WEAR_RULES } from "../src/modules/wear/wear.service.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const item = (key: string, slot: string, rarity: string, extra: object) =>
  [key, { name: key, type: "gear", slot, rarity, level: 1, vocations: [], price: 10, sell: 1, desc: "", ...extra }];
const content = () => new InMemoryContentRepository({
  version: 1, merchants: [],
  items: [
    item("lamina", "weapon", "rare", { attack: 50, durability: 3 }), item("couro", "body", "common", { armor: 5, durability: 5 }),
    item("anel", "ring", "common", {}),
  ],
} as never);

async function setup() {
  const test = await buildTestApp({ content: content() });
  app = test.app;
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email: "uso@example.com", password: "senha123", name: "Uso", character: { name: "Gasto", vocation: "Knight" } },
  });
  const token = reg.json().token as string;
  const id = reg.json().player.id as number;
  test.itemsRepo.byPlayer.set(id, { slots: 20, bag: [], equipment: { weapon: "lamina", body: "couro", ring: "anel" }, ammo: 0 });
  const call = async (method: "GET" | "POST", path: string, payload?: object) => {
    const res = await app.inject({ method, url: `/players/${id}/${path}`, headers: { authorization: `Bearer ${token}` }, payload });
    return res.json();
  };
  const hunt = async (cleared: boolean) => {
    const { runId } = await call("POST", "stages/dark_forest/start", {});
    return call("POST", "stages/dark_forest/runs", { runId, cleared, kills: 0 });
  };
  return { ...test, id, call, hunt };
}

describe("wear", () => {
  it("each hunt, won or lost, spends one use of what is worn; at zero the item is out until repaired", async () => {
    const t = await setup();
    const strong = (await t.duels.statsOf(t.id)).attack;
    expect((await t.hunt(true)).gear.wear).toEqual([{ itemKey: "lamina", usesLeft: 2 }, { itemKey: "couro", usesLeft: 4 }]);
    await t.hunt(false);
    // The enchantment has its own count: it stays when the blade breaks, and waits while it is broken.
    await t.enchantmentRepo.set(t.id, "lamina_ardente", 9, "lamina");
    const third = (await t.hunt(false)).gear;
    expect([third.broken, third.endedEnchantments]).toEqual([["lamina"], []]);
    const fourth = (await t.hunt(true)).gear;
    expect(fourth.broken).toEqual([]);
    expect(fourth.wear).toEqual([{ itemKey: "lamina", usesLeft: 0 }, { itemKey: "couro", usesLeft: 1 }]);
    expect(fourth.enchantments).toEqual([{ kind: "lamina_ardente", itemKey: "lamina", usesLeft: 8 }]);
    expect((await t.duels.statsOf(t.id)).attack).toBe(strong - 50);

    // Off it goes, but not back on.
    await t.call("POST", "items/unequip", { slot: "weapon" });
    expect((await t.call("POST", "items/equip", { index: 0 })).error).toBe("ITEM_BROKEN");

    expect((await t.call("POST", "wear/repair", { item: "anel" })).error).toBe("NOTHING_TO_REPAIR");
    const gold = await t.goldRepo.balance(t.id);
    await t.goldRepo.spend(t.id, gold, "repair", null);
    expect((await t.call("POST", "wear/repair", { item: "lamina" })).error).toBe("NOT_ENOUGH_GOLD");
    await t.gold.grant(t.id, 100, "from_save", "test");
    const fixed = await t.call("POST", "wear/repair", { item: "lamina" });
    expect([fixed.spent, fixed.gold, fixed.wear]).toEqual([12, 88, [{ itemKey: "couro", usesLeft: 1 }]]);
    expect((await t.call("POST", "items/equip", { index: 0 })).equipment.weapon).toBe("lamina");
    // Everything at once.
    expect((await t.call("POST", "wear/repair", {})).spent).toBe(4);
    expect((await t.call("GET", "wear")).wear).toEqual([]);
  });

  it("an enchantment leaves its slot at its own zero, with the item still good", async () => {
    const t = await setup();
    await t.enchantmentRepo.set(t.id, "pele_de_pedra", 1, "couro");
    const { gear } = await t.hunt(true);
    expect([gear.endedEnchantments, gear.enchantments, gear.broken]).toEqual([["pele_de_pedra"], [], []]);
  });

  it("costs by rarity and by the uses lost", () => {
    expect(repairCost({ durability: 40, rarity: "legendary" }, 0)).toBe(40 * WEAR_RULES.repairPerUse.legendary!);
    expect(repairCost({ durability: 40, rarity: "epic" }, 39)).toBe(7);
    expect(repairCost(undefined, 0)).toBe(0);
  });
});
