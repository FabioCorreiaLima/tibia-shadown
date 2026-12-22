import { readFileSync } from "node:fs";
import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { ENCHANTMENT_RULES } from "../src/modules/enchantments/enchantment-rules.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

describe("enchantments", () => {
  it("give every material of the catalog a use, and fit the database", () => {
    const { items } = JSON.parse(readFileSync(new URL("../../items/data/items.json", import.meta.url), "utf8")) as { items: Record<string, { type: string }> };
    const materials = Object.keys(items).filter((key) => items[key]!.type === "material").sort();
    const used = Object.values(ENCHANTMENT_RULES.kinds).flatMap((rule) => Object.keys(rule.materials)).sort();
    expect(used).toEqual(materials);
    // home_enchantment.kind is varchar(32).
    for (const kind of Object.keys(ENCHANTMENT_RULES.kinds)) expect(kind.length).toBeLessThanOrEqual(32);
  });

  it("count in duels only for what isn't of the stages", async () => {
    const test = await buildTestApp();
    app = test.app;
    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "duelo@example.com", password: "senha123", name: "Fabio", character: { name: "Duelista", vocation: "Knight" } },
    });
    const id = (await app.inject({ method: "GET", url: "/players", headers: auth(reg.json().token) })).json().items[0].id as number;
    test.itemsRepo.byPlayer.set(id, { slots: 20, bag: [], equipment: { weapon: "sword_short", body: "armor_leather" }, ammo: 0 });
    const plain = await test.duels.statsOf(id);
    await test.enchantmentRepo.set(id, "mente_veloz", 40, "sword_short");
    await test.enchantmentRepo.set(id, "couraca_runica", 40, "armor_leather");
    expect(await test.duels.statsOf(id)).toEqual({ ...plain, defense: plain.defense + 8 });
  });

  it("go on the worn weapon or armor, take gold and materials, are renewed to the full uses and end", async () => {
    const test = await buildTestApp();
    app = test.app;
    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "encanto@example.com", password: "senha123", name: "Fabio", character: { name: "Encantado", vocation: "Knight" } },
    });
    const token = reg.json().token as string;
    const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    const base = `/players/${playerId}/enchantments`;
    // The bag and gear the server keeps (home_inventoryitem and home_equipmentitem).
    const put = async (bag: Array<{ id: string; qty: number }>, equipment: Record<string, string>) =>
      test.itemsRepo.byPlayer.set(playerId, { slots: 20, bag: bag.map((s) => ({ ...s })), equipment, ammo: 0 });
    const enchant = (kind: string) => app.inject({ method: "POST", url: base, headers: auth(token), payload: { kind } });

    const active = async () => (await app.inject({ method: "GET", url: base, headers: auth(token) })).json().active;

    expect((await enchant("nada")).statusCode).toBe(404);
    await put([], {});
    expect((await enchant("lamina_ardente")).json().error).toBe("NO_ITEM_IN_SLOT");
    await put([{ id: "cristal_flamejante", qty: 4 }, { id: "marfim_afiado", qty: 3 }], { weapon: "sword_short", body: "armor_leather" });
    expect((await enchant("lamina_ardente")).json().error).toBe("MISSING_MATERIALS");

    const bag = [{ id: "cristal_flamejante", qty: 12 }, { id: "marfim_afiado", qty: 7 }, { id: "cerne_petreo", qty: 5 },
      { id: "quitina_refrataria", qty: 3 }, { id: "seiva_apodrecida", qty: 5 }, { id: "calice_abencoado", qty: 3 }];
    await put(bag, { weapon: "sword_short", body: "armor_leather" });
    expect((await enchant("lamina_ardente")).json().error).toBe("NOT_ENOUGH_GOLD");
    await test.gold.grant(playerId, 2000, "from_save", "test");
    const cost = ENCHANTMENT_RULES.kinds.lamina_ardente.cost;

    const first = (await enchant("lamina_ardente")).json();
    expect([first.spent, first.gold, first.itemKey]).toEqual([cost, 2000 - cost, "sword_short"]);
    expect(first.active[0].usesLeft).toBe(ENCHANTMENT_RULES.uses);
    expect(first.items.bag.slice(0, 2)).toEqual([{ id: "cristal_flamejante", qty: 7 }, { id: "marfim_afiado", qty: 4 }]);
    expect((await test.itemsRepo.load(playerId)).bag[0]).toEqual({ id: "cristal_flamejante", qty: 7 });

    expect((await enchant("lamina_ardente")).json().error).toBe("ENCHANTMENT_FULL");
    await test.wear.spendUse(playerId);
    expect((await active())[0].usesLeft).toBe(ENCHANTMENT_RULES.uses - 1);
    expect((await enchant("lamina_ardente")).json().active[0].usesLeft).toBe(ENCHANTMENT_RULES.uses);

    // The armor holds one enchantment: a second kind replaces the first.
    await enchant("pele_de_pedra");
    const swapped = (await enchant("sangue_forte")).json();
    expect(swapped.active.map((e: { kind: string; itemKey: string }) => `${e.kind}:${e.itemKey}`).sort())
      .toEqual(["lamina_ardente:sword_short", "sangue_forte:armor_leather"]);

    // Only what is worn spends uses, and the slot is empty after the last one.
    await put(bag, { body: "armor_leather" });
    for (let i = 0; i < ENCHANTMENT_RULES.uses; i++) await test.wear.spendUse(playerId);
    expect(await active()).toEqual([{ kind: "lamina_ardente", itemKey: "sword_short", usesLeft: ENCHANTMENT_RULES.uses }]);
  });
});
