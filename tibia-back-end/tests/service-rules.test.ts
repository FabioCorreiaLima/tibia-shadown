import type { FastifyInstance } from "fastify";
import { afterEach, describe, expect, it } from "vitest";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { experienceForLevel } from "../src/modules/stages/run-experience.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const SWORD = { name: "Espada", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 100, sell: 30, desc: "", attack: 100 };
const LEGENDARY = { rarity: "legendary" as const, attack: 40, defense: 0 };

async function setup(startLevel = 1) {
  let now = Date.UTC(2026, 0, 10, 15);
  const content = new InMemoryContentRepository({
    version: 1, items: [["sword", SWORD as never]], merchants: [["ferreira", { name: "Tália", items: ["sword"] }]],
  });
  const t = await buildTestApp({ startLevel, content, clock: () => now });
  app = t.app;
  const made = (await app.inject({
    method: "POST", url: "/auth/register", payload: { email: "a@example.com", password: "senha123", character: { name: "Ana", vocation: "Knight" } },
  })).json();
  const id = made.player.id as number;
  const post = (path: string, payload?: object) =>
    app.inject({ method: "POST", url: `/players/${id}${path}`, headers: { authorization: `Bearer ${made.token}` }, payload });
  const setBag = (bag: { id: string; qty: number; quality?: typeof LEGENDARY; locked?: boolean }[]) =>
    t.itemsRepo.update(id, (it) => { it.bag = bag; });
  return { ...t, id, post, setBag, wait: (ms: number) => { now += ms; } };
}

describe("a character's level", () => {
  it("is told to the online world only after it is saved", async () => {
    const { id, post, players, playerRepo, stages, wait } = await setup();
    const told: number[] = [];
    players.onLevel = (_id, level) => told.push(level);
    playerRepo.players[0]!.experience = experienceForLevel(1) - 1;
    const finish = async () => {
      const { runId } = (await post("/stages/dark_forest/start")).json();
      wait(300_000);
      return (await post("/stages/dark_forest/runs", { runId, cleared: true, kills: 30 })).statusCode;
    };
    // The wear comes after the experience in the same change, which is undone whole.
    const { wear } = (stages as unknown as { deps: { wear: { spendUse: () => Promise<unknown> } } }).deps;
    const spendUse = wear.spendUse;
    wear.spendUse = async () => { throw new Error("fell over"); };
    expect(await finish()).toBe(500);
    expect([told, playerRepo.players[0]!.level]).toEqual([[], 1]);
    wear.spendUse = spendUse;
    expect(await finish()).toBe(201);
    expect(told).toEqual([playerRepo.players[0]!.level]);
    expect(told[0]).toBeGreaterThan(1);
  });
});

describe("selling one piece without saying which", () => {
  it("keeps what makes it better on the market", async () => {
    const { post, setBag } = await setup(10);
    await setBag([{ id: "sword", qty: 1, quality: LEGENDARY }]);
    const sold = await post("/market", { item: "sword", quantity: 1, price: 50, currency: "gold" });
    expect(sold.json().listing.quality).toEqual(LEGENDARY);
    const back = await post(`/market/${sold.json().listing.id}/cancel`);
    expect(back.json().items.bag).toEqual([{ id: "sword", qty: 1, quality: LEGENDARY }]);
  });

  it("takes the most ordinary one that isn't locked", async () => {
    const { post, setBag } = await setup();
    await setBag([{ id: "sword", qty: 1, quality: LEGENDARY }, { id: "sword", qty: 1 }, { id: "sword", qty: 1, locked: true }]);
    expect((await post("/shop/sell", { item: "sword" })).json().items.bag)
      .toEqual([{ id: "sword", qty: 1, quality: LEGENDARY }, { id: "sword", qty: 1, locked: true }]);
    await setBag([{ id: "sword", qty: 1, locked: true }]);
    expect((await post("/shop/sell", { item: "sword" })).json().error).toBe("ITEM_LOCKED");
    await setBag([]);
    expect((await post("/shop/sell", { item: "sword" })).json().error).toBe("ITEM_NOT_IN_BAG");
  });
});
