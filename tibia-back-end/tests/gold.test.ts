import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { GOLD_RULES } from "../src/modules/gold/gold.service.js";
import type { GoldService } from "../src/modules/gold/gold.service.js";
import { marketFee } from "../src/modules/market/market.service.js";

let app: FastifyInstance;
let gold: GoldService;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const item = (extra: Record<string, unknown>) => ({
  name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 1, sell: 1, desc: "", ...extra,
});
const DAY = 86_400_000;
let now = Date.UTC(2026, 11, 18, 15);

async function player(email: string, name: string) {
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email, password: "senha123", name: "Fabio", character: { name, vocation: "Knight" } },
  });
  const token = reg.json().token as string;
  const id = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
  const wallet = async () => (await app.inject({ method: "GET", url: `/players/${id}/gold`, headers: auth(token) })).json();
  return { token, id, wallet };
}

async function setup() {
  now = Date.UTC(2026, 11, 18, 15);
  const content = new InMemoryContentRepository({
    version: 1,
    items: [
      ["sword_rusty", item({ attack: 10, price: 150, sell: 40 }) as never],
      ["potion_health", item({ type: "potion", slot: "", stack: 20, price: 30, sell: 8 }) as never],
      ["relic", item({ price: 9000, sell: 0 }) as never],
    ],
    merchants: [["ferreira", { name: "Tália", items: ["sword_rusty"] }]],
  });
  ({ app, gold } = await buildTestApp({ startLevel: 10, content, clock: () => now }));
}

describe("gold", () => {
  it("pays the daily prize once a game day and shows it in the wallet", async () => {
    await setup();
    const ana = await player("ouro@example.com", "Ana Ouro");
    expect(await ana.wallet()).toMatchObject({ gold: 0, daily: { amount: GOLD_RULES.daily, available: true } });
    const daily = await app.inject({ method: "POST", url: `/players/${ana.id}/gold/daily`, headers: auth(ana.token) });
    expect(daily.json()).toEqual({ gained: GOLD_RULES.daily, balance: GOLD_RULES.daily });
    const again = await app.inject({ method: "POST", url: `/players/${ana.id}/gold/daily`, headers: auth(ana.token) });
    expect(again.json().error).toBe("DAILY_CLAIMED");
    expect((await ana.wallet()).daily.available).toBe(false);
    now += DAY;
    expect((await ana.wallet()).daily.available).toBe(true);
  });

  it("buys only what the merchant sells, for gold, and sells only what the bag on the server holds", async () => {
    await setup();
    const ana = await player("loja@example.com", "Ana Loja");
    const buy = (merchant: string, it: string, quantity = 1) =>
      app.inject({ method: "POST", url: `/players/${ana.id}/shop/buy`, headers: auth(ana.token), payload: { merchant, item: it, quantity } });
    const sell = (it: string, quantity = 1) =>
      app.inject({ method: "POST", url: `/players/${ana.id}/shop/sell`, headers: auth(ana.token), payload: { item: it, quantity } });

    expect((await buy("ferreira", "sword_rusty")).json().error).toBe("NOT_ENOUGH_GOLD");
    await gold.grant(ana.id, 400, "from_save", "test");
    expect((await buy("ferreira", "potion_health")).json().error).toBe("NOT_SOLD_HERE");
    expect((await buy("", "relic")).json().error).toBe("NOT_SOLD_HERE");
    const bought = (await buy("ferreira", "sword_rusty", 2)).json();
    expect([bought.spent, bought.gold]).toEqual([300, 100]);
    // Swords don't stack: each one takes a place of its own in the bag kept on the server.
    expect(bought.items.bag.filter((s: { id: string }) => s.id === "sword_rusty")).toHaveLength(2);
    // The town market sells what any merchant sells.
    await gold.grant(ana.id, 150, "from_save", "test-2");
    expect((await buy("", "sword_rusty")).json().gold).toBe(100);

    expect((await sell("relic")).json().error).toBe("NOT_BOUGHT");
    const sold = (await sell("potion_health", 5)).json();
    expect([sold.earned, sold.gold]).toEqual([40, 140]);
    expect(sold.items.bag.some((s: { id: string }) => s.id === "potion_health")).toBe(false);
    // The five potions of the starter kit are gone, so there is nothing left to sell.
    expect((await sell("potion_health")).json().error).toBe("ITEM_NOT_IN_BAG");
    expect((await ana.wallet()).gold).toBe(140);
  });

  it("gives gold for the monsters of a finished run", async () => {
    await setup();
    const ana = await player("caca@example.com", "Ana Caca");
    const base = `/players/${ana.id}/stages/dark_forest`;
    const run = await app.inject({ method: "POST", url: `${base}/start`, headers: auth(ana.token), payload: {} });
    now += 300_000;
    const done = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(ana.token), payload: { runId: run.json().runId, cleared: true, kills: 40 } });
    expect(done.json().gold).toEqual({ gained: 40 * GOLD_RULES.perKill, balance: 40 * GOLD_RULES.perKill });
    expect((await ana.wallet()).gold).toBe(40 * GOLD_RULES.perKill);
  });

  it("lets the seller price a market offer in gold and pays it in gold", async () => {
    await setup();
    const seller = await player("vende-ouro@example.com", "Vende Ouro");
    const buyer = await player("compra-ouro@example.com", "Compra Ouro");
    const offer = await app.inject({
      method: "POST", url: `/players/${seller.id}/market`, headers: auth(seller.token),
      payload: { item: "potion_health", quantity: 3, price: 200, currency: "gold" },
    });
    expect(offer.json().listing.currency).toBe("gold");
    const listingId = offer.json().listing.id as number;
    const poor = await app.inject({ method: "POST", url: `/players/${buyer.id}/market/${listingId}/buy`, headers: auth(buyer.token) });
    expect(poor.json().error).toBe("NOT_ENOUGH_GOLD");

    await gold.grant(buyer.id, 250, "from_save", "test");
    const gemsBefore = (await app.inject({ method: "GET", url: `/players/${buyer.id}/gems`, headers: auth(buyer.token) })).json().gems;
    const bought = (await app.inject({ method: "POST", url: `/players/${buyer.id}/market/${listingId}/buy`, headers: auth(buyer.token) })).json();
    expect([bought.currency, bought.spent, bought.gold]).toEqual(["gold", 200, 50]);
    expect((await seller.wallet()).gold).toBe(200 - marketFee(200));
    // Gems stay as they were: the offer was in gold.
    expect((await app.inject({ method: "GET", url: `/players/${buyer.id}/gems`, headers: auth(buyer.token) })).json().gems).toBe(gemsBefore);
  });
});
