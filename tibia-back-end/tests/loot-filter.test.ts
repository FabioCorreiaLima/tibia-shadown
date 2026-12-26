import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import type { LootPlan } from "../src/modules/inventory/loot.service.js";
import { fewItems, signUp } from "./sign-up.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

async function hunter() {
  const built = await buildTestApp({ content: fewItems() });
  ({ app } = built);
  const player = await signUp(app, "Filtra");
  const deliver = (plan: LootPlan, ref = "run:1") => built.services.lootFilter.deliver(player.id, plan, { kills: 100, cleared: true }, ref);
  return { ...built, ...player, cheap: "sword_a", other: "sword_b", deliver };
}

describe("item filter", () => {
  it("sells what is in the list and keeps the better pieces", async () => {
    const { call, cheap, other, deliver } = await hunter();
    expect((await call("POST", "/loot-filter", { item: cheap, ignored: true })).json()).toEqual({ ignored: [cheap] });
    const before = (await call("GET", "/gold")).json().gold as number;
    const plan: LootPlan = {
      drops: [{ kill: 1, monster: "bat", id: cheap, qty: 2 }, { kill: 2, monster: "bat", id: other, qty: 1 }, { kill: 900, monster: "bat", id: cheap, qty: 5 }],
      boss: [{ id: cheap, qty: 1, quality: { rarity: "rare", attack: 1, defense: 0 } }],
    };
    const got = await deliver(plan);
    const worth = 10;
    expect(got.sold).toEqual({ items: 2, gold: worth });
    expect(got.balance).toBe(before + worth);
    expect(got.loot.map((l) => l.id)).toEqual([other, cheap]);
    expect(got.lootLost).toBe(0);
  });

  it("asks for an item merchants buy, and can be undone", async () => {
    const { call, cheap, deliver } = await hunter();
    expect((await call("POST", "/loot-filter", { item: "relic", ignored: true })).json().error).toBe("NOT_BOUGHT");
    expect((await call("POST", "/loot-filter", { item: "nada", ignored: true })).statusCode).toBe(404);
    await call("POST", "/loot-filter", { item: cheap, ignored: true });
    await call("POST", "/loot-filter", { item: cheap, ignored: true });
    expect((await call("GET", "/loot-filter")).json().ignored).toEqual([cheap]);
    expect((await call("POST", "/loot-filter", { item: cheap, ignored: false })).json().ignored).toEqual([]);
    expect(await deliver({ drops: [{ kill: 1, monster: "bat", id: cheap, qty: 1 }], boss: [] })).toMatchObject({ sold: { items: 0, gold: 0 }, balance: null });
  });
});
