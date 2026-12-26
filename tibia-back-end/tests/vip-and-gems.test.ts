import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { InMemoryPlayerItemsRepository } from "../src/modules/inventory/player-items.memory-repository.js";
import { marketFee } from "../src/modules/market/market.service.js";
import { STAMINA_RULES } from "../src/modules/stamina/stamina-rules.js";
import { VIP_RULES } from "../src/modules/vip/vip-rules.js";
import { buildTestApp } from "./helpers.js";

const DAY = 86_400_000;
let app: FastifyInstance;
let now: number;
let built: Awaited<ReturnType<typeof buildTestApp>>;
let itemsRepo: InMemoryPlayerItemsRepository;
afterEach(async () => app?.close());

async function setup(startLevel = 10) {
  now = Date.UTC(2026, 11, 26, 12);
  const potion = { name: "Poção de Stamina", type: "consumable", slot: "", rarity: "uncommon", level: 1, vocations: [], price: 500, sell: 125, desc: "", stack: 20 };
  const content = new InMemoryContentRepository({ version: 1, items: [["potion_stamina", potion as never]], merchants: [] });
  built = await buildTestApp({ startLevel, content, clock: () => now });
  ({ app, itemsRepo } = built);
}

async function player(name: string) {
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email: `${name.toLowerCase()}@example.com`, password: "senha123", name: "Ana", character: { name, vocation: "Knight" } },
  });
  const headers = { authorization: `Bearer ${reg.json().token}` };
  const id = (await app.inject({ method: "GET", url: "/players", headers })).json().items[0].id as number;
  const call = async (method: "GET" | "POST", path: string, payload?: object) => {
    const res = await app.inject({ method, url: `/players/${id}${path}`, headers, ...(payload ? { payload } : {}) });
    return { status: res.statusCode, body: res.json() };
  };
  const wallet = async () => ({ gems: (await call("GET", "/gems")).body.gems as number, gold: (await call("GET", "/gold")).body.gold as number });
  return { id, call, wallet };
}

describe("VIP", () => {
  it("is paid with gems, adds up and ends by itself", async () => {
    await setup();
    const p = await player("Vipada");
    expect((await p.call("GET", "/vip")).body).toMatchObject({ active: false, until: null });
    expect((await p.call("POST", "/vip", { plan: "week" })).body.error).toBe("NOT_ENOUGH_GEMS");
    expect((await p.call("POST", "/vip", { plan: "year" })).body.error).toBe("VIP_PLAN_NOT_FOUND");

    await built.services.gems.reward(p.id, 2_000, "exchange_back", "test");
    const { gems } = await p.wallet();
    const week = await p.call("POST", "/vip", { plan: "week" });
    expect(week.body).toMatchObject({ spent: VIP_RULES.plans.week!.gems, gems: gems - VIP_RULES.plans.week!.gems });
    await p.call("POST", "/vip", { plan: "month" });
    expect((await p.call("GET", "/vip")).body.until).toBe(new Date(now + 37 * DAY).toISOString());
    expect((await p.call("GET", "/stamina")).body.max).toBe(STAMINA_RULES.vip.max);
    expect(await built.services.vip.experienceMultiplier(p.id)).toBeCloseTo(1.1);

    now += 37 * DAY + 1;
    expect((await p.call("GET", "/vip")).body.active).toBe(false);
    expect((await p.call("GET", "/stamina")).body.max).toBe(STAMINA_RULES.free.max);
    expect(await built.services.vip.experienceMultiplier(p.id)).toBe(1);
  });
});

describe("the stamina potion", () => {
  it("gives stamina once a day and stays in the bag when it would give nothing", async () => {
    await setup();
    const p = await player("Sedenta");
    itemsRepo.byPlayer.set(p.id, { slots: 20, bag: [{ id: "potion_stamina", qty: 3 }], equipment: {}, ammo: 0 });
    const drink = () => p.call("POST", "/items/use", { index: 0 });
    const left = async () => (await p.call("GET", "/items")).body.bag[0]?.qty;

    expect((await drink()).body.error).toBe("STAMINA_FULL");
    expect(await left()).toBe(3);
    const account = built.playerRepo.players.find((x) => x.id === p.id)!.accountId;
    for (let i = 0; i < 2; i++) await built.services.stamina.spend(account, p.id, "raidBoss");
    const drunk = await drink();
    expect(drunk.body.stamina).toMatchObject({ current: 20, potion: { available: false } });
    expect((await drink()).body.error).toBe("STAMINA_POTION_USED");
    expect(await left()).toBe(2);
    now += DAY;
    await built.services.stamina.spend(account, p.id, "raidBoss");
    expect((await drink()).status).toBe(200);
  });
});

describe("gems for gold", () => {
  it("moves gems to the buyer and gold, minus the fee, to the seller", async () => {
    await setup();
    const [seller, buyer] = [await player("Vendedora"), await player("Comprador")];
    await built.services.gems.reward(seller.id, 100, "exchange_back", "test");
    await built.services.gold.grant(buyer.id, 5_000, "bestiary", "test");
    const [s, b] = [await seller.wallet(), await buyer.wallet()];

    const offer = await seller.call("POST", "/gem-offers", { gems: 60, gold: 3_000 });
    expect(offer.body.gems).toBe(s.gems - 60);
    const path = `/gem-offers/${offer.body.id}`;
    expect((await seller.call("POST", `${path}/buy`)).body.error).toBe("OWN_LISTING");
    expect((await buyer.call("POST", `${path}/cancel`)).body.error).toBe("LISTING_GONE");
    // The two refusals put the offer back.
    expect((await buyer.call("GET", "/gem-offers")).body.offers).toMatchObject([{ gems: 60, gold: 3_000, sellerName: "Vendedora" }]);

    const bought = await buyer.call("POST", `${path}/buy`);
    expect(bought.body).toMatchObject({ bought: 60, spent: 3_000, gems: b.gems + 60, gold: b.gold - 3_000 });
    expect(await seller.wallet()).toEqual({ gems: s.gems - 60, gold: s.gold + 3_000 - marketFee(3_000) });
    expect((await buyer.call("POST", `${path}/buy`)).body.error).toBe("LISTING_GONE");
  });

  it("gives the gems back, limits the offers and refuses who can't pay", async () => {
    await setup();
    const [seller, buyer] = [await player("Vendedora"), await player("Comprador")];
    await built.services.gems.reward(seller.id, 100, "exchange_back", "test");
    const before = await seller.wallet();
    const ids: number[] = [];
    for (let i = 0; i < 5; i++) ids.push((await seller.call("POST", "/gem-offers", { gems: 5, gold: 900_000 })).body.id);
    expect((await seller.call("POST", "/gem-offers", { gems: 5, gold: 10 })).body.error).toBe("TOO_MANY_LISTINGS");
    expect((await buyer.call("POST", `/gem-offers/${ids[0]}/buy`)).body.error).toBe("NOT_ENOUGH_GOLD");
    for (const id of ids) expect((await seller.call("POST", `/gem-offers/${id}/cancel`)).status).toBe(200);
    expect(await seller.wallet()).toEqual(before);
    expect((await seller.call("POST", "/gem-offers", { gems: 5_000, gold: 10 })).body.error).toBe("NOT_ENOUGH_GEMS");
    expect((await seller.call("GET", "/gem-offers")).body.mine).toEqual([]);
  });

  it("opens with the market", async () => {
    await setup(1);
    const p = await player("Novata");
    expect((await p.call("POST", "/gem-offers", { gems: 5, gold: 10 })).body.error).toBe("MARKET_LEVEL");
  });
});
