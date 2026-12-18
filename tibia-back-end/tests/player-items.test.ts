import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { InMemoryPlayerItemsRepository } from "../src/modules/inventory/player-items.memory-repository.js";

let app: FastifyInstance;
let itemsRepo: InMemoryPlayerItemsRepository;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const item = (extra: Record<string, unknown>) => ({
  name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 1, sell: 1, desc: "", ...extra,
});

async function setup() {
  const content = new InMemoryContentRepository({
    version: 1,
    items: [
      ["sword_short", item({ attack: 8 }) as never],
      ["sword_rusty", item({ attack: 10 }) as never],
      ["axe_war", item({ level: 30 }) as never],
      ["wand_spark", item({ type: "wand", vocations: ["sorcerer"] }) as never],
      ["armor_leather", item({ type: "armor", slot: "body" }) as never],
      ["potion_health", item({ type: "consumable", slot: "", stack: 20, effect: "heal" }) as never],
      ["brasa_eterna", item({ type: "material", slot: "", stack: 50, drops_in: ["fogo_1"] }) as never],
    ],
    merchants: [],
  });
  const test = await buildTestApp({ content, lootRoll: () => 0 });
  app = test.app;
  itemsRepo = test.itemsRepo;
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email: "itens@x.com", password: "senha123", name: "Fabio", character: { name: "Bolsa", vocation: "Knight" } },
  });
  const token = reg.json().token as string;
  const id = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
  itemsRepo.byPlayer.set(id, {
    slots: 20,
    bag: [{ id: "sword_rusty", qty: 1 }, { id: "potion_health", qty: 3 }, { id: "axe_war", qty: 1 }, { id: "wand_spark", qty: 1 }],
    equipment: { weapon: "sword_short", body: "armor_leather" },
    ammo: 0,
  });
  const base = `/players/${id}/items`;
  const post = (path: string, payload: Record<string, unknown>) =>
    app.inject({ method: "POST", url: `${base}/${path}`, headers: auth(token), payload });
  return { token, id, base, post, services: test };
}

describe("player items on the server", () => {
  it("shows the bag and gear the server keeps, and only to the owner", async () => {
    const { token, base } = await setup();
    const view = (await app.inject({ method: "GET", url: base, headers: auth(token) })).json();
    expect(view.equipment).toEqual({ weapon: "sword_short", body: "armor_leather" });
    expect(view.bag).toHaveLength(4);
    expect((await app.inject({ method: "GET", url: base })).statusCode).toBe(401);
  });

  it("equips by swapping with what was worn, and refuses what the character can't wear", async () => {
    const { post } = await setup();
    const equipped = (await post("equip", { index: 0 })).json();
    expect(equipped.equipment.weapon).toBe("sword_rusty");
    expect(equipped.bag[0]).toEqual({ id: "sword_short", qty: 1 });
    expect((await post("equip", { index: 2 })).json().error).toBe("CANNOT_WEAR");
    expect((await post("equip", { index: 3 })).json().error).toBe("CANNOT_WEAR");
    expect((await post("equip", { index: 1 })).json().error).toBe("NOT_WEARABLE");
  });

  it("unequips into the bag, moves, uses and discards", async () => {
    const { id, post } = await setup();
    const off = (await post("unequip", { slot: "body" })).json();
    expect(off.equipment.body).toBeUndefined();
    expect(off.bag.at(-1)).toEqual({ id: "armor_leather", qty: 1 });
    expect((await post("unequip", { slot: "body" })).json().error).toBe("NOTHING_WORN");
    const moved = (await post("move", { from: 1, to: 0 })).json();
    expect(moved.bag[0]).toEqual({ id: "potion_health", qty: 3 });
    const used = (await post("use", { index: 0 })).json();
    expect(used.used).toBe("potion_health");
    expect(used.items.bag[0]).toEqual({ id: "potion_health", qty: 2 });
    const thrown = (await post("discard", { index: 0, quantity: 2 })).json();
    expect(thrown.discarded).toEqual({ id: "potion_health", qty: 2 });
    expect((await itemsRepo.load(id)).bag.some((s) => s.id === "potion_health")).toBe(false);
  });

  it("refuses to unequip into a full bag", async () => {
    const { id, post } = await setup();
    itemsRepo.byPlayer.set(id, {
      slots: 2, bag: [{ id: "sword_rusty", qty: 1 }, { id: "axe_war", qty: 1 }], equipment: { body: "armor_leather" }, ammo: 0,
    });
    expect((await post("unequip", { slot: "body" })).json().error).toBe("BAG_FULL");
  });

  it("rolls the loot of a cleared hunt on the server, with the stage's materials", async () => {
    const { id, services } = await setup();
    const { loot, items } = await services.playerItems.grantLoot(id, "fogo_1", 1);
    expect(loot.some((l: { id: string }) => l.id === "brasa_eterna")).toBe(true);
    expect(loot.every((l: { id: string }) => l.id !== "axe_war")).toBe(true);
    expect(items.bag.some((s: { id: string }) => s.id === "brasa_eterna")).toBe(true);
    expect((await itemsRepo.load(id)).bag.length).toBe(items.bag.length);
  });
});
