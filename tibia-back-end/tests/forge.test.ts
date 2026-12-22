import type { InMemoryDustRepository } from "../src/modules/forge/dust.memory-repository.js";
import { InMemoryPlayerItemsRepository } from "../src/modules/inventory/player-items.memory-repository.js";
import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { FORGE_RULES, forgedValue } from "../src/modules/forge/forge-rules.js";
import type { GoldService } from "../src/modules/gold/gold.service.js";

let app: FastifyInstance;
let gold: GoldService;
afterEach(async () => app?.close());

const STARTING_GOLD = 2500;
const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const item = (extra: Record<string, unknown>) => ({
  name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 1, sell: 1, desc: "", ...extra,
});

async function setup(rolls: number[]) {
  const content = new InMemoryContentRepository({
    version: 1,
    items: [["sword_rusty", item({ attack: 10, dust: 5 }) as never], ["potion_health", item({ type: "potion", slot: "" }) as never]],
    merchants: [],
  });
  let i = 0;
  let itemsRepo!: InMemoryPlayerItemsRepository;
  let dustRepo!: InMemoryDustRepository;
  ({ app, gold, itemsRepo, dustRepo } = await buildTestApp({ content, forgeRoll: () => rolls[i++ % rolls.length] }));
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email: "forja@example.com", password: "senha123", name: "Fabio", character: { name: "Ferreiro", vocation: "Knight" } },
  });
  const token = reg.json().token as string;
  const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
  // Enough gold for +1, +2 and +3 (300 + 600 + 1200 = 2100), not for +4 (2000 more).
  await gold.grant(playerId, STARTING_GOLD, "from_save", "test");
  await dustRepo.grant(playerId, 1000, "dismantle", null);
  // The forge works on what is worn: the rusty sword, with a spare one in the bag.
  itemsRepo.byPlayer.set(playerId, { slots: 20, bag: [{ id: "sword_rusty", qty: 1 }], equipment: { weapon: "sword_rusty" }, ammo: 0 });
  return { token, base: `/players/${playerId}/forge`, itemsRepo, dustRepo, playerId };
}

describe("forge", () => {
  it("raises the tier, spends gold on every try and keeps the tier on a failed try", async () => {
    // 0 works at any chance; 99 fails at every chance below 100.
    const { token, base } = await setup([0, 99, 0]);
    const first = (await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } })).json();
    expect([first.success, first.tier, first.spent]).toEqual([true, 1, FORGE_RULES.costs[0]]);
    expect(first.gold).toBe(STARTING_GOLD - FORGE_RULES.costs[0]);

    const failed = (await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } })).json();
    expect([failed.success, failed.tier]).toEqual([false, 1]);
    expect(failed.gold).toBe(STARTING_GOLD - FORGE_RULES.costs[0] - FORGE_RULES.costs[1]);

    const third = (await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } })).json();
    expect([third.success, third.tier]).toEqual([true, 2]);

    const status = (await app.inject({ method: "GET", url: base, headers: auth(token) })).json();
    expect(status.upgrades).toEqual([{ itemKey: "sword_rusty", tier: 2 }]);
    expect(status.rules.maxTier).toBe(10);
  });

  it("goes to +10 and then up in rarity, for sure and only up to legendary", async () => {
    const { token, base, dustRepo, playerId } = await setup([0]);
    await gold.grant(playerId, 100_000, "from_save", "more");
    await dustRepo.grant(playerId, 20_000, "dismantle", null);
    const post = async (url: string) => (await app.inject({ method: "POST", url, headers: auth(token), payload: { item: "sword_rusty" } })).json();
    expect((await post(`${base}/rarity`)).error).toBe("TIER_TOO_LOW");
    for (let t = 1; t <= 10; t++) expect((await post(base)).tier).toBe(t);
    expect((await post(base)).error).toBe("MAX_TIER");
    const before = await gold.balance(playerId);
    expect(await post(`${base}/rarity`)).toMatchObject({ rarity: "uncommon", quality: { rarity: "uncommon", defense: 0 }, spent: 2000, spentDust: 300, gold: before - 2000 });
    let attack = 0;
    for (const rarity of ["rare", "epic", "legendary"]) {
      const { quality, items } = await post(`${base}/rarity`);
      expect(quality.rarity).toBe(rarity);
      expect(quality.attack).toBeGreaterThan(attack);
      attack = quality.attack;
      // Only the worn piece: the spare one in the bag stays ordinary.
      expect([items.equipment_quality, items.bag]).toEqual([{ weapon: quality }, [{ id: "sword_rusty", qty: 1 }]]);
    }
    expect((await post(`${base}/rarity`)).error).toBe("MAX_RARITY");
    const status = (await app.inject({ method: "GET", url: base, headers: auth(token) })).json();
    expect(status.upgrades).toEqual([{ itemKey: "sword_rusty", tier: 10 }]);
  });

  it("has a price and a chance for every try, never easier than the one before", () => {
    for (const list of [FORGE_RULES.costs, FORGE_RULES.dust, FORGE_RULES.chances]) expect(list).toHaveLength(FORGE_RULES.maxTier);
    FORGE_RULES.chances.forEach((chance, i) => expect(chance).toBeLessThanOrEqual(FORGE_RULES.chances[i - 1] ?? 100));
  });

  it("adds a tenth of the item for each tier", () => {
    expect(forgedValue(40, undefined)).toBe(40);
    expect(forgedValue(40, 5)).toBe(60);
    expect(forgedValue(40, 10)).toBe(80);
    expect(forgedValue(1, 1)).toBe(2);
    expect(forgedValue(0, 10)).toBe(0);
  });

  it("turns bag items into dust, spends it on every try and records what was destroyed", async () => {
    const { token, base, itemsRepo, dustRepo, playerId } = await setup([0]);
    await dustRepo.spend(playerId, 990, "forge", null);
    const post = (url: string, payload: object) => app.inject({ method: "POST", url, headers: auth(token), payload });
    const poor = await post(base, { item: "sword_rusty" });
    expect(poor.json().error).toBe("NOT_ENOUGH_DUST");
    // The gold of the refused try came back with it.
    expect(await gold.balance(playerId)).toBe(STARTING_GOLD);

    itemsRepo.byPlayer.set(playerId, {
      slots: 20, bag: [{ id: "potion_health", qty: 1 }, { id: "sword_rusty", qty: 1, locked: true }, { id: "sword_rusty", qty: 2 }],
      equipment: { weapon: "sword_rusty" }, ammo: 0,
    });
    const dismantle = (index: number, item: string, quantity = 1) => post(`${base}/dismantle`, { index, item, quantity });
    expect((await dismantle(0, "potion_health")).json().error).toBe("NO_DUST");
    expect((await dismantle(1, "sword_rusty")).json().error).toBe("ITEM_LOCKED");
    // The game thought a sword was there, but the bag changed.
    expect((await dismantle(0, "sword_rusty")).statusCode).toBe(409);
    const done = (await dismantle(2, "sword_rusty", 2)).json();
    expect(done).toMatchObject({ gained: 10, dust: 20 });
    expect(done.items.bag).toEqual([{ id: "potion_health", qty: 1 }, { id: "sword_rusty", qty: 1, locked: true }]);
    expect(itemsRepo.destroyed).toEqual([{ playerId, name: "x", qty: 2 }]);
    expect((await post(base, { item: "sword_rusty" })).json()).toMatchObject({ success: true, spentDust: 20, dust: 0 });
  });

  it("refuses unknown items, items that can't be forged and tries without gold", async () => {
    const { token, base, itemsRepo, playerId } = await setup([0]);
    const unknown = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "nada" } });
    expect(unknown.statusCode).toBe(404);
    const potion = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "potion_health" } });
    expect(potion.json().error).toBe("NOT_FORGEABLE");
    // A sword only in the bag can't go to the forge.
    itemsRepo.byPlayer.set(playerId, { slots: 20, bag: [{ id: "sword_rusty", qty: 1 }], equipment: {}, ammo: 0 });
    const loose = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } });
    expect(loose.json().error).toBe("ITEM_NOT_WORN");
    itemsRepo.byPlayer.set(playerId, { slots: 20, bag: [], equipment: { weapon: "sword_rusty" }, ammo: 0 });
    for (let t = 0; t < 3; t++) {
      expect((await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } })).statusCode).toBe(200);
    }
    const poor = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } });
    expect(poor.statusCode).toBe(422);
    expect(poor.json().error).toBe("NOT_ENOUGH_GOLD");
    expect((await app.inject({ method: "GET", url: base, headers: auth(token) })).json().upgrades[0].tier).toBe(3);
  });
});
