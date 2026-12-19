import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { ENCHANTMENT_RULES } from "../src/modules/enchantments/enchantment.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const HOUR = 3_600_000;

describe("enchantments", () => {
  it("go on the worn weapon or armor, take gold and materials, add up to the cap and end", async () => {
    let now = 9_000_000;
    const test = await buildTestApp({ clock: () => now });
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
    expect(first.active[0].secondsLeft).toBe(6 * 3600);
    expect(first.items.bag.slice(0, 2)).toEqual([{ id: "cristal_flamejante", qty: 7 }, { id: "marfim_afiado", qty: 4 }]);
    expect((await test.itemsRepo.load(playerId)).bag[0]).toEqual({ id: "cristal_flamejante", qty: 7 });

    now += 1000;
    const second = (await enchant("lamina_ardente")).json();
    expect(second.active[0].secondsLeft).toBe(12 * 3600 - 1);
    now += 1000;
    expect((await enchant("lamina_ardente")).json().error).toBe("ENCHANTMENT_FULL");

    // The armor holds one enchantment: a second kind replaces the first.
    await enchant("pele_de_pedra");
    const swapped = (await enchant("sangue_forte")).json();
    expect(swapped.active.map((e: { kind: string; itemKey: string }) => `${e.kind}:${e.itemKey}`).sort())
      .toEqual(["lamina_ardente:sword_short", "sangue_forte:armor_leather"]);

    now += 13 * HOUR;
    expect((await app.inject({ method: "GET", url: base, headers: auth(token) })).json().active).toEqual([]);
  });
});
