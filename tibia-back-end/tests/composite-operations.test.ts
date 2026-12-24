import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { FORGE_RULES } from "../src/modules/forge/forge-rules.js";
import { GUILD_RULES } from "../src/modules/guilds/guild.service.js";

// Forge, enchantment, NPC shop and guild founding are each one unit of work:
// if a step in the middle fails, gold, gems, bag and tiers stay as they were,
// and the same request works once the fault is gone.

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const item = (extra: Record<string, unknown>) => ({
  name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 1, sell: 1, desc: "", ...extra,
});

/** Makes one call of `obj[name]` throw, as if the database fell over at that step. */
function failOnce<T extends object>(obj: T, name: keyof T, when: (args: unknown[]) => boolean = () => true) {
  const original = obj[name] as unknown as (...args: unknown[]) => unknown;
  let done = false;
  (obj as Record<string, unknown>)[name as string] = function (this: unknown, ...args: unknown[]) {
    if (!done && when(args)) {
      done = true;
      return Promise.reject(new Error(`fell over at ${String(name)}`));
    }
    return original.apply(this, args);
  };
}

async function setup() {
  const content = new InMemoryContentRepository({
    version: 1,
    items: [
      ["sword_rusty", item({ attack: 10, price: 150, sell: 40, durability: 40 }) as never],
      ["potion_health", item({ type: "potion", slot: "", stack: 20, price: 30, sell: 8 }) as never],
    ],
    merchants: [["ferreira", { name: "Tália", items: ["sword_rusty"] }]],
  });
  const t = await buildTestApp({ startLevel: 20, content, forgeRoll: () => 0 });
  app = t.app;
  const player = async (email: string, name: string) => {
    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email, password: "senha123", name: "Fabio", character: { name, vocation: "Knight" } },
    });
    const token = reg.json().token as string;
    const id = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    // Reading the gems gives the welcome gems, as the game does on start.
    await app.inject({ method: "GET", url: `/players/${id}/gems`, headers: auth(token) });
    return { token, id };
  };
  const ana = await player("ana@example.com", "Ana Teste");
  await t.gold.grant(ana.id, 3000, "from_save", "test");
  const state = async () => ({
    gold: await t.goldRepo.balance(ana.id),
    dust: await t.dustRepo.balance(ana.id),
    gems: await t.gemRepo.balance(ana.id),
    items: JSON.stringify(await t.itemsRepo.load(ana.id)),
    tiers: JSON.stringify(await t.forgeRepo.list(ana.id)),
    enchantments: JSON.stringify(await t.enchantmentRepo.list(ana.id)),
    guild: (await t.guildRepo.membershipOf(ana.id)) === null,
  });
  const post = (path: string, payload: Record<string, unknown>) =>
    app.inject({ method: "POST", url: `/players/${ana.id}/${path}`, headers: auth(ana.token), payload });
  return { ...t, ana, state, post };
}

describe("composite operations", () => {
  it("forge: a failure on the tier step gives the gold back, and the next try works", async () => {
    const t = await setup();
    t.itemsRepo.byPlayer.set(t.ana.id, { slots: 20, bag: [], equipment: { weapon: "sword_rusty" }, ammo: 0 });
    await t.dustRepo.grant(t.ana.id, 100, "dismantle", null);
    const before = await t.state();
    failOnce(t.forgeRepo, "raise");
    expect((await t.post("forge", { item: "sword_rusty" })).statusCode).toBe(500);
    expect(await t.state()).toEqual(before);
    const ok = await t.post("forge", { item: "sword_rusty" });
    expect([ok.statusCode, ok.json().success, ok.json().tier]).toEqual([200, true, 1]);
    expect(await t.goldRepo.balance(t.ana.id)).toBe(before.gold - FORGE_RULES.costs[0]);
  });

  it("enchantment: a failure on saving the enchantment keeps gold and materials", async () => {
    const t = await setup();
    t.itemsRepo.byPlayer.set(t.ana.id, {
      slots: 20,
      bag: [{ id: "cristal_flamejante", qty: 12 }, { id: "marfim_afiado", qty: 7 }, { id: "cerne_petreo", qty: 5 }],
      equipment: { weapon: "sword_short" },
      ammo: 0,
    });
    const before = await t.state();
    failOnce(t.enchantmentRepo, "set");
    expect((await t.post("enchantments", { kind: "lamina_ardente" })).statusCode).toBe(500);
    expect(await t.state()).toEqual(before);
    const ok = await t.post("enchantments", { kind: "lamina_ardente" });
    expect(ok.statusCode).toBe(200);
    expect(ok.json().gold).toBeLessThan(before.gold);
  });

  it("enchantment: a failure on taking the materials keeps the gold", async () => {
    const t = await setup();
    t.itemsRepo.byPlayer.set(t.ana.id, {
      slots: 20,
      bag: [{ id: "cristal_flamejante", qty: 12 }, { id: "marfim_afiado", qty: 7 }, { id: "cerne_petreo", qty: 5 }],
      equipment: { weapon: "sword_short" },
      ammo: 0,
    });
    const before = await t.state();
    failOnce(t.itemsRepo, "update");
    expect((await t.post("enchantments", { kind: "lamina_ardente" })).statusCode).toBe(500);
    expect(await t.state()).toEqual(before);
  });

  it("repair: a failure on fixing the item keeps the gold", async () => {
    const t = await setup();
    t.itemsRepo.byPlayer.set(t.ana.id, { slots: 20, bag: [], equipment: { weapon: "sword_rusty" }, ammo: 0 });
    await t.wearRepo.save(t.ana.id, [{ itemKey: "sword_rusty", usesLeft: 10 }]);
    const before = await t.state();
    failOnce(t.wearRepo, "clear");
    expect((await t.post("wear/repair", {})).statusCode).toBe(500);
    expect(await t.state()).toEqual(before);
    expect((await t.post("wear/repair", {})).json()).toMatchObject({ spent: 30, gold: before.gold - 30, wear: [] });
  });

  it("shop buy: a failure on delivering the item keeps the gold", async () => {
    const t = await setup();
    t.itemsRepo.byPlayer.set(t.ana.id, { slots: 20, bag: [], equipment: {}, ammo: 0 });
    const before = await t.state();
    failOnce(t.itemsRepo, "update");
    expect((await t.post("shop/buy", { merchant: "ferreira", item: "sword_rusty", quantity: 1 })).statusCode).toBe(500);
    expect(await t.state()).toEqual(before);
    const ok = await t.post("shop/buy", { merchant: "ferreira", item: "sword_rusty", quantity: 1 });
    expect([ok.statusCode, ok.json().gold]).toEqual([200, before.gold - 150]);
  });

  it("shop sell: a failure on paying the gold keeps the bag", async () => {
    const t = await setup();
    t.itemsRepo.byPlayer.set(t.ana.id, { slots: 20, bag: [{ id: "potion_health", qty: 5 }], equipment: {}, ammo: 0 });
    const before = await t.state();
    failOnce(t.goldRepo, "grant", (args) => args[2] === "npc_sale");
    expect((await t.post("shop/sell", { item: "potion_health", quantity: 5 })).statusCode).toBe(500);
    expect(await t.state()).toEqual(before);
    const ok = await t.post("shop/sell", { item: "potion_health", quantity: 5 });
    expect([ok.statusCode, ok.json().earned]).toEqual([200, 40]);
  });

  it("guild: a failure on creating it keeps the gems, and a taken name costs nothing", async () => {
    const t = await setup();
    const before = await t.state();
    failOnce(t.guildRepo, "create");
    expect((await t.post("guild", { name: "Lobos da Noite" })).statusCode).toBe(500);
    expect(await t.state()).toEqual(before);
    expect((await t.post("guild", { name: "Lobos da Noite" })).statusCode).toBe(201);
    expect(await t.gemRepo.balance(t.ana.id)).toBe(before.gems - GUILD_RULES.createCost);

    const bia = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "bia@example.com", password: "senha123", name: "Fabio", character: { name: "Bia Teste", vocation: "Knight" } },
    });
    const token = bia.json().token as string;
    const id = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    await app.inject({ method: "GET", url: `/players/${id}/gems`, headers: auth(token) });
    const gems = await t.gemRepo.balance(id);
    const taken = await app.inject({ method: "POST", url: `/players/${id}/guild`, headers: auth(token), payload: { name: "lobos da noite" } });
    expect([taken.statusCode, taken.json().error]).toEqual([409, "GUILD_NAME_TAKEN"]);
    expect(await t.gemRepo.balance(id)).toBe(gems);
  });
});
