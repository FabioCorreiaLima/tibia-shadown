import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { marketFee } from "../src/modules/market/market.service.js";

// Each market change is one unit of work: if any step fails, offer, wallets,
// bags and the sales log stay as they were; and two requests at once never pay
// or deliver twice.

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const item = (extra: Record<string, unknown>) => ({
  name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 1, sell: 1, desc: "", ...extra,
});

async function setup() {
  const content = new InMemoryContentRepository({
    version: 1,
    items: [["sword_rusty", item({ attack: 10 }) as never], ["potion_health", item({ type: "potion", slot: "", stack: 20 }) as never]],
    merchants: [],
  });
  const t = await buildTestApp({ startLevel: 10, content });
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
    return { token, id, base: `/players/${id}/market` };
  };
  const seller = await player("vende@example.com", "Vendedora");
  const buyer = await player("compra@example.com", "Comprador");
  t.itemsRepo.byPlayer.set(seller.id, { slots: 20, bag: [{ id: "sword_rusty", qty: 1 }], equipment: {}, ammo: 0 });
  t.itemsRepo.byPlayer.set(buyer.id, { slots: 20, bag: [], equipment: {}, ammo: 0 });
  const offer = (await app.inject({ method: "POST", url: seller.base, headers: auth(seller.token), payload: { item: "sword_rusty", quantity: 1, price: 20 } })).json();
  const state = async () => ({
    sellerGems: await t.gemRepo.balance(seller.id),
    buyerGems: await t.gemRepo.balance(buyer.id),
    sellerBag: (await t.itemsRepo.load(seller.id)).bag.filter((s) => s.id === "sword_rusty").length,
    buyerBag: (await t.itemsRepo.load(buyer.id)).bag.filter((s) => s.id === "sword_rusty").length,
    listings: (await t.marketRepo.list({ page: 1, pageSize: 50 })).total,
    sales: t.marketRepo.sales.length,
  });
  return { ...t, seller, buyer, listingId: offer.listing.id as number, state };
}

const buy = (who: { base: string; token: string }, id: number) =>
  app.inject({ method: "POST", url: `${who.base}/${id}/buy`, headers: auth(who.token) });

/**
 * Makes one call of `obj[name]` throw, as if the database fell over at that
 * step; with `when`, only a call whose arguments match.
 */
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

describe("market transactions", () => {
  for (const step of ["pay the seller", "log the sale", "deliver the item"] as const) {
    it(`a failure while trying to ${step} undoes the whole purchase`, async () => {
      const t = await setup();
      const before = await t.state();
      if (step === "pay the seller") {
        // The seller is paid with a grant; the buyer only spends.
        failOnce(t.gemRepo, "grant", (args) => args[2] === "market_sale");
      } else if (step === "log the sale") {
        failOnce(t.marketRepo, "logSale");
      } else {
        failOnce(t.itemsRepo, "update");
      }
      const res = await buy(t.buyer, t.listingId);
      expect(res.statusCode).toBe(500);
      expect(await t.state()).toEqual(before);
      // Once the fault is gone, the same offer sells normally.
      expect((await buy(t.buyer, t.listingId)).statusCode).toBe(200);
      expect(await t.state()).toEqual({
        ...before,
        sellerGems: before.sellerGems + 20 - marketFee(20),
        buyerGems: before.buyerGems - 20,
        buyerBag: 1,
        listings: 0,
        sales: 1,
      });
    });
  }

  it("two purchases of the same offer at once: one pays and gets it, the other changes nothing", async () => {
    const t = await setup();
    const third = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "outro@example.com", password: "senha123", name: "Fabio", character: { name: "Outro", vocation: "Knight" } },
    });
    const token = third.json().token as string;
    const id = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    await app.inject({ method: "GET", url: `/players/${id}/gems`, headers: auth(token) });
    const other = { token, base: `/players/${id}/market` };
    const before = await t.state();
    const otherGems = await t.gemRepo.balance(id);

    const [a, b] = await Promise.all([buy(t.buyer, t.listingId), buy(other, t.listingId)]);
    expect([a.statusCode, b.statusCode].sort()).toEqual([200, 409]);
    const after = await t.state();
    const buyerWon = a.statusCode === 200;
    expect(after.sellerGems).toBe(before.sellerGems + 20 - marketFee(20));
    expect(after.buyerGems).toBe(buyerWon ? before.buyerGems - 20 : before.buyerGems);
    expect(await t.gemRepo.balance(id)).toBe(buyerWon ? otherGems : otherGems - 20);
    expect(after.sales).toBe(1);
    expect(after.listings).toBe(0);
  });

  it("a purchase repeated after it went through (a retry after a timeout) doesn't pay twice", async () => {
    const t = await setup();
    const before = await t.state();
    expect((await buy(t.buyer, t.listingId)).statusCode).toBe(200);
    const again = await buy(t.buyer, t.listingId);
    expect(again.json().error).toBe("LISTING_GONE");
    const after = await t.state();
    expect(after.buyerGems).toBe(before.buyerGems - 20);
    expect(after.buyerBag).toBe(1);
    expect(after.sales).toBe(1);
  });

  it("a cancel and a purchase at once: the sword ends up with exactly one of them", async () => {
    const t = await setup();
    const before = await t.state();
    const [bought, cancelled] = await Promise.all([
      buy(t.buyer, t.listingId),
      app.inject({ method: "POST", url: `${t.seller.base}/${t.listingId}/cancel`, headers: auth(t.seller.token) }),
    ]);
    expect([bought.statusCode, cancelled.statusCode].filter((c) => c === 200)).toHaveLength(1);
    const after = await t.state();
    expect(after.sellerBag + after.buyerBag).toBe(1);
    expect(after.listings).toBe(0);
    if (bought.statusCode === 200) {
      expect(after.buyerGems).toBe(before.buyerGems - 20);
      expect(after.sales).toBe(1);
    } else {
      expect(after.buyerGems).toBe(before.buyerGems);
      expect(after.sales).toBe(0);
    }
  });

  it("taking an offer back into a full bag keeps it on the market", async () => {
    const t = await setup();
    t.itemsRepo.byPlayer.set(t.seller.id, { slots: 1, bag: [{ id: "potion_health", qty: 20 }], equipment: {}, ammo: 0 });
    const before = await t.state();
    const res = await app.inject({ method: "POST", url: `${t.seller.base}/${t.listingId}/cancel`, headers: auth(t.seller.token) });
    expect(res.json().error).toBe("BAG_FULL");
    expect(await t.state()).toEqual(before);
  });

  it("a failure while making the offer gives the item back", async () => {
    const t = await setup();
    t.itemsRepo.byPlayer.set(t.seller.id, { slots: 20, bag: [{ id: "sword_rusty", qty: 1 }], equipment: {}, ammo: 0 });
    const before = await t.state();
    failOnce(t.marketRepo, "create");
    const res = await app.inject({ method: "POST", url: t.seller.base, headers: auth(t.seller.token), payload: { item: "sword_rusty", quantity: 1, price: 20 } });
    expect(res.statusCode).toBe(500);
    expect(await t.state()).toEqual(before);
  });
});
