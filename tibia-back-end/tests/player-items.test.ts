import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { GOLD_RULES } from "../src/modules/gold/gold.service.js";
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

  it("keeps a locked item: worn and used, never thrown away or spent, and the lock goes with it", async () => {
    const { id, post, services } = await setup();
    expect((await post("lock", { index: 0, locked: true })).json().bag[0]).toEqual({ id: "sword_rusty", qty: 1, locked: true });
    expect((await post("discard", { index: 0, quantity: 1 })).json().error).toBe("ITEM_LOCKED");
    await expect(services.playerItems.take(id, [{ id: "sword_rusty", qty: 1 }])).rejects.toMatchObject({ code: "ITEM_LOCKED" });
    const worn = (await post("equip", { index: 0 })).json();
    expect(worn.equipment_locked).toEqual(["weapon"]);
    expect(worn.bag[0]).toEqual({ id: "sword_short", qty: 1 });
    const off = (await post("unequip", { slot: "weapon" })).json();
    expect(off.equipment_locked).toEqual([]);
    expect(off.bag.at(-1)).toEqual({ id: "sword_rusty", qty: 1, locked: true });
    await post("lock", { index: 1, locked: true });
    expect((await post("use", { index: 1 })).json().items.bag[1]).toEqual({ id: "potion_health", qty: 2, locked: true });
    expect((await post("lock", { slot: "body", locked: true })).json().equipment_locked).toEqual(["body"]);
    expect((await post("lock", { slot: "body", locked: false })).json().equipment_locked).toEqual([]);
    expect((await post("lock", { slot: "ring", locked: true })).json().error).toBe("NOTHING_WORN");
    // Only the free ones are sold when one of the stacks is locked.
    itemsRepo.byPlayer.set(id, { slots: 20, bag: [{ id: "axe_war", qty: 1 }, { id: "axe_war", qty: 1, locked: true }], equipment: {}, ammo: 0 });
    expect((await services.playerItems.take(id, [{ id: "axe_war", qty: 1 }])).bag).toEqual([{ id: "axe_war", qty: 1, locked: true }]);
  });

  it("refuses to unequip into a full bag", async () => {
    const { id, post } = await setup();
    itemsRepo.byPlayer.set(id, {
      slots: 2, bag: [{ id: "sword_rusty", qty: 1 }, { id: "axe_war", qty: 1 }], equipment: { body: "armor_leather" }, ammo: 0,
    });
    expect((await post("unequip", { slot: "body" })).json().error).toBe("BAG_FULL");
  });

  it("rolls the drops by the level of the stage and pays only what was earned", async () => {
    const { id, services } = await setup();
    const low = await services.loot.rollLoot({ id: "fogo_1", levelRequired: 1 });
    expect(low.drops.length).toBeGreaterThan(0);
    expect(low.drops.map((d: { kill: number }) => d.kill)).toEqual([...low.drops.map((d: { kill: number }) => d.kill)].sort((a, b) => a - b));
    // A level 1 stage never drops the high level axe, whoever is playing.
    expect([...low.drops, ...low.boss].every((l: { id: string }) => l.id !== "axe_war")).toBe(true);
    expect(low.boss.some((l: { id: string }) => l.id === "brasa_eterna")).toBe(true);

    // Lost before the first drop: nothing. Lost after it: the monsters' items, not the boss's.
    expect((await services.playerItems.grantLoot(id, low, { kills: 0, cleared: false })).loot).toEqual([]);
    const lost = await services.playerItems.grantLoot(id, low, { kills: low.drops[0]!.kill, cleared: false });
    expect(lost.loot).toEqual([{ id: low.drops[0]!.id, qty: 1 }]);

    const won = await services.playerItems.grantLoot(id, low, { kills: 0, cleared: true });
    expect(won.loot.some((l: { id: string }) => l.id === "brasa_eterna")).toBe(true);
    expect((await itemsRepo.load(id)).bag.length).toBe(won.items.bag.length);
  });

  it("drops items near the level of the stage when there are some", async () => {
    const { services } = await setup();
    // Only the level 30 axe is near a level 30 stage; the level 1 items are too low.
    const plan = await services.loot.rollLoot({ id: "x", levelRequired: 30 });
    expect(plan.drops.every((d: { id: string }) => d.id === "axe_war")).toBe(true);
    expect(plan.boss).toEqual([{ id: "axe_war", qty: 1 }, { id: "axe_war", qty: 1 }]);
  });

  it("lets a legendary fall from the high stages, likelier with danger", async () => {
    const content = new InMemoryContentRepository({
      version: 1,
      items: [
        ["epic_axe", item({ rarity: "epic", level: 60 }) as never], ["crown", item({ rarity: "legendary", level: 200 }) as never],
        ["far_crown", item({ rarity: "legendary", level: 400 }) as never],
        ["arrow", item({ rarity: "legendary", level: 150, type: "ammo", slot: "ammo" }) as never],
      ],
      merchants: [],
    });
    let share = 0;
    const services = await buildTestApp({ content, lootRoll: (max) => Math.min(max - 1, Math.floor(max * share)) });
    app = services.app;
    const only = (boss: boolean) => ({ key: boss ? "king" : "orc", name: "", family: "", boss, quantity: 1, items: [{ id: "epic_axe", weight: 10, min: 1, max: 1 }] });
    services.lootTables.creatures = [only(false), only(true)];
    const chanceOf = async (levelRequired: number) => {
      const { monsters, boss } = await services.loot.possibleLoot({ id: "x", levelRequired });
      const of = (items: { id: string; chance: number }[]) => items.find((i) => i.id === "crown")?.chance ?? 0;
      expect([...monsters.items, ...boss.items].some((i) => i.id === "far_crown" || i.id === "arrow")).toBe(false);
      return [of(monsters.items), of(boss.items)];
    };
    expect(await chanceOf(45)).toEqual([0, 0]);
    expect((await chanceOf(50))[0]).toBe(0);
    expect((await chanceOf(50))[1]).toBeCloseTo(0.03);
    expect((await chanceOf(100))[0]).toBeCloseTo(0.01);
    // A roll at 95% of the list: an epic at normal danger, the legendary at the highest.
    share = 0.95;
    expect((await services.loot.rollLoot({ id: "x", levelRequired: 60 }, 0)).boss[0]!.id).toBe("epic_axe");
    expect((await services.loot.rollLoot({ id: "x", levelRequired: 60 }, 5)).boss[0]!.id).toBe("crown");
  });

  it("gives each monster its own list, by how common it is", async () => {
    const { id: hunter, services } = await setup();
    const one = (id: string, weight = 1) => ({ id, weight, min: 1, max: 1 });
    services.lootTables.creatures = [
      { key: "mage", name: "Mago", family: "", boss: false, quantity: 3, items: [one("wand_spark", 3), one("potion_health"), one("axe_war", 50)] },
      { key: "orc", name: "Orc", family: "", boss: false, quantity: 1, items: [one("sword_rusty")] },
      { key: "visitor", name: "Visitante", family: "", boss: false, quantity: 0, items: [one("sword_short")] },
      { key: "giant", name: "Gigante", family: "", boss: false, quantity: 9, items: [one("axe_war")] },
      { key: "king", name: "Rei", family: "", boss: true, quantity: 1, items: [one("armor_leather")] },
    ];
    const stage = { id: "x", levelRequired: 1 };
    const { monsters, boss } = await services.loot.possibleLoot(stage);
    // Not the visitor, and not the giant: its only item is far above this stage.
    expect(monsters.creatures).toEqual([
      { key: "mage", name: "Mago", items: [{ id: "potion_health", chance: 0.25 }, { id: "wand_spark", chance: 0.75 }] },
      { key: "orc", name: "Orc", items: [{ id: "sword_rusty", chance: 1 }] },
    ]);
    expect(Object.fromEntries(monsters.items.map((i) => [i.id, i.chance]))).toEqual({ potion_health: 0.1875, sword_rusty: 0.25, wand_spark: 0.5625 });
    expect(boss.items).toEqual([{ id: "armor_leather", chance: 1 }]);
    const plan = await services.loot.rollLoot(stage);
    // This dice always comes up first, so each drop brings the second one of who has any luck.
    expect(plan.drops.map((d) => d.fortune)).toEqual(Array.from({ length: 6 }, () => [undefined, 1]).flat());
    const earned = async (fortune?: number) =>
      (await services.playerItems.grantLoot(hunter, plan, { kills: plan.drops[0]!.kill, cleared: false, fortune })).loot.length;
    expect([await earned(), await earned(1), await earned(100)]).toEqual([1, 2, 2]);
    expect(plan.drops.every((d) => d.monster === "mage" && d.id === "wand_spark")).toBe(true);
    services.lootTables.creatures = [];
    expect((await services.loot.rollLoot(stage)).drops).toEqual([]);
  });

  it("lets a boss leave a rare prize far above the stage", async () => {
    const { services } = await setup();
    services.lootTables.creatures = [
      { key: "king", name: "Rei", family: "", boss: true, quantity: 1, items: [
        { id: "sword_rusty", weight: 3, min: 1, max: 1 }, { id: "axe_war", weight: 1, min: 1, max: 1, anyLevel: true }] },
    ];
    const { boss } = await services.loot.possibleLoot({ id: "x", levelRequired: 1 });
    expect(boss.items).toEqual([{ id: "axe_war", chance: 0.25 }, { id: "sword_rusty", chance: 0.75 }]);
  });

  it("tells who drops what in every stage", async () => {
    const { services } = await setup();
    const res = await services.app.inject({ method: "GET", url: "/stages/drops" });
    expect(res.statusCode).toBe(200);
    const { stages } = res.json();
    expect(stages.map((s: { stageId: string }) => s.stageId)).toEqual(["dark_forest", "poison_swamp"]);
    // The level 30 axe is near the swamp (35) and out of reach of the forest (1).
    expect(stages[0].monsters.flatMap((m: { items: string[] }) => m.items)).not.toContain("axe_war");
    expect(stages[1].monsters.flatMap((m: { items: string[] }) => m.items)).toContain("axe_war");
  });

  it("counts what didn't fit in the bag", async () => {
    const { id, services } = await setup();
    itemsRepo.byPlayer.set(id, { slots: 1, bag: [{ id: "axe_war", qty: 1 }], equipment: {}, ammo: 0 });
    const got = await services.playerItems.grantLoot(id, { drops: [], boss: [{ id: "armor_leather", qty: 1 }] }, { kills: 0, cleared: true });
    expect(got).toMatchObject({ loot: [], lootLost: 1 });
  });

  it("tells before the trip what a stage pays and can drop, with the odds of the real roll", async () => {
    const { services } = await setup();
    const stage = (await services.app.inject({ method: "GET", url: "/stages" })).json().items[0];
    const res = await app.inject({ method: "GET", url: `/stages/${stage.id}/info` });
    expect(res.statusCode).toBe(200);
    const info = res.json();
    expect(info).toMatchObject({ stageId: stage.id, huntSeconds: 300, goldPerKill: GOLD_RULES.perKill, clearGems: 5 });
    const { monsters, boss } = info.loot;
    // The level 30 axe is out of reach of a low stage; materials only come from the boss.
    const ids = monsters.items.map((i: { id: string }) => i.id);
    expect(ids).toContain("sword_rusty");
    expect(ids).not.toContain("axe_war");
    expect(ids).not.toContain("brasa_eterna");
    const sum = monsters.items.reduce((s: number, i: { chance: number }) => s + i.chance, 0);
    expect(sum).toBeCloseTo(1);
    expect(boss.count).toBe(2);
    expect((await app.inject({ method: "GET", url: "/stages/nao_existe/info" })).statusCode).toBe(404);
  });
});
