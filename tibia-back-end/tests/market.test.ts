import { InMemoryPlayerItemsRepository } from "../src/modules/inventory/player-items.memory-repository.js";
import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { MARKET_RULES, marketFee } from "../src/modules/market/market.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const item = (extra: Record<string, unknown>) => ({
  name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 1, sell: 1, desc: "", ...extra,
});
let now = Date.UTC(2026, 11, 18, 12);
let itemsRepo: InMemoryPlayerItemsRepository;

async function player(email: string, name: string) {
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email, password: "senha123", name: "Fabio", character: { name, vocation: "Knight" } },
  });
  const token = reg.json().token as string;
  const id = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
  const gems = async () => (await app.inject({ method: "GET", url: `/players/${id}/gems`, headers: auth(token) })).json();
  return { token, id, base: `/players/${id}/market`, gems };
}

async function setup() {
  now = Date.UTC(2026, 11, 18, 12);
  const content = new InMemoryContentRepository({
    version: 1,
    items: [["sword_rusty", item({ attack: 10 }) as never], ["potion_health", item({ type: "potion", slot: "", stack: 20 }) as never]],
    merchants: [],
  });
  ({ app, itemsRepo } = await buildTestApp({ startLevel: 10, content, clock: () => now }));
  return { seller: await player("vende@example.com", "Vendedora"), buyer: await player("compra@example.com", "Comprador") };
}

describe("player market", () => {
  it("finds offers by the kind of item and by the vocation that wears it", async () => {
    const { seller } = await setup();
    itemsRepo.byPlayer.set(seller.id, { slots: 20, bag: [{ id: "sword_rusty", qty: 1 }, { id: "potion_health", qty: 1 }], equipment: {}, ammo: 0 });
    for (const [key, price] of [["sword_rusty", 5], ["potion_health", 6]] as const)
      await app.inject({ method: "POST", url: seller.base, headers: auth(seller.token), payload: { item: key, quantity: 1, price } });
    const found = async (query: string) =>
      (await app.inject({ method: "GET", url: `/market?${query}` })).json().items.map((l: { itemKey: string }) => l.itemKey);
    expect(await found("type=potion")).toEqual(["potion_health"]);
    // Nothing to wear in a potion; the sword is for every vocation.
    expect(await found("vocation=druid")).toEqual(["sword_rusty"]);
    expect(await found("type=wand")).toEqual([]);
  });

  it("sells a whole offer for gems, pays the seller minus the fee and logs nothing twice", async () => {
    const { seller, buyer } = await setup();
    const sold = await app.inject({ method: "POST", url: seller.base, headers: auth(seller.token), payload: { item: "potion_health", quantity: 5, price: 20 } });
    expect(sold.statusCode).toBe(200);
    const listingId = sold.json().listing.id as number;
    expect(sold.json().fee).toBe(marketFee(20));

    const open = (await app.inject({ method: "GET", url: "/market" })).json();
    expect(open.items.map((l: { itemKey: string; sellerName: string }) => [l.itemKey, l.sellerName])).toEqual([["potion_health", "Vendedora"]]);

    const own = await app.inject({ method: "POST", url: `${seller.base}/${listingId}/buy`, headers: auth(seller.token) });
    expect(own.json().error).toBe("OWN_LISTING");

    const before = (await seller.gems()).gems as number;
    const bought = await app.inject({ method: "POST", url: `${buyer.base}/${listingId}/buy`, headers: auth(buyer.token) });
    expect(bought.statusCode).toBe(200);
    expect(bought.json()).toMatchObject({ itemKey: "potion_health", quantity: 5, spent: 20, gems: 30 - 20 });
    expect((await seller.gems()).gems).toBe(before + 20 - marketFee(20));

    const again = await app.inject({ method: "POST", url: `${buyer.base}/${listingId}/buy`, headers: auth(buyer.token) });
    expect(again.json().error).toBe("LISTING_GONE");
    expect((await buyer.gems()).gems).toBe(10);
  });

  it("checks quantity, gems and the offer limit, takes offers back and hides old ones", async () => {
    const { seller, buyer } = await setup();
    // Twelve swords in the seller's bag on the server, enough for every offer below.
    itemsRepo.byPlayer.set(seller.id, { slots: 20, bag: Array.from({ length: 12 }, () => ({ id: "sword_rusty", qty: 1 })), equipment: {}, ammo: 0 });
    const tooMany = await app.inject({ method: "POST", url: seller.base, headers: auth(seller.token), payload: { item: "sword_rusty", quantity: 2, price: 10 } });
    expect(tooMany.json().error).toBe("INVALID_QUANTITY");
    const unknown = await app.inject({ method: "POST", url: seller.base, headers: auth(seller.token), payload: { item: "nada", quantity: 1, price: 10 } });
    expect(unknown.json().error).toBe("ITEM_NOT_FOUND");

    const pricey = (await app.inject({ method: "POST", url: seller.base, headers: auth(seller.token), payload: { item: "sword_rusty", quantity: 1, price: 500 } })).json();
    const poor = await app.inject({ method: "POST", url: `${buyer.base}/${pricey.listing.id}/buy`, headers: auth(buyer.token) });
    expect(poor.json().error).toBe("NOT_ENOUGH_GEMS");

    const back = await app.inject({ method: "POST", url: `${seller.base}/${pricey.listing.id}/cancel`, headers: auth(seller.token) });
    expect(back.json()).toMatchObject({ itemKey: "sword_rusty", quantity: 1 });
    // The sword went back into the bag on the server.
    expect(back.json().items.bag.filter((s: { id: string }) => s.id === "sword_rusty")).toHaveLength(12);
    const notYours = await app.inject({ method: "POST", url: `${buyer.base}/${pricey.listing.id}/cancel`, headers: auth(buyer.token) });
    expect(notYours.json().error).toBe("LISTING_GONE");

    for (let i = 0; i < MARKET_RULES.maxListings; i++) {
      await app.inject({ method: "POST", url: seller.base, headers: auth(seller.token), payload: { item: "sword_rusty", quantity: 1, price: 10 } });
    }
    const full = await app.inject({ method: "POST", url: seller.base, headers: auth(seller.token), payload: { item: "sword_rusty", quantity: 1, price: 10 } });
    expect(full.json().error).toBe("TOO_MANY_LISTINGS");

    now += (MARKET_RULES.days + 1) * 86_400_000;
    expect((await app.inject({ method: "GET", url: "/market" })).json().items).toHaveLength(0);
    const mine = (await app.inject({ method: "GET", url: seller.base, headers: auth(seller.token) })).json();
    expect(mine.listings).toHaveLength(MARKET_RULES.maxListings);
    expect(mine.listings.every((l: { expired: boolean }) => l.expired)).toBe(true);
    const late = await app.inject({ method: "POST", url: `${buyer.base}/${mine.listings[0].id}/buy`, headers: auth(buyer.token) });
    expect(late.json().error).toBe("LISTING_GONE");
  });
});
