import { describe, expect, it } from "vitest";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { buildTestApp } from "./helpers.js";

const sword = { name: "Espada", type: "weapon", slot: "weapon", rarity: "common", level: 1, vocations: ["knight"], price: 10, sell: 3, desc: "Uma espada.", attack: 5 };
const potion = { name: "Poção", type: "potion", slot: "", rarity: "common", level: 1, vocations: [], price: 5, sell: 1, desc: "Cura.", effect: "heal", stack: 100 };

describe("content", () => {
  it("returns the version without signing in", async () => {
    const { app } = await buildTestApp({ content: new InMemoryContentRepository({ version: 3, items: [], merchants: [] }) });
    const res = await app.inject({ method: "GET", url: "/content/version" });
    expect(res.statusCode).toBe(200);
    expect(res.json()).toEqual({ version: 3 });
    await app.close();
  });

  it("returns items in order and the merchants", async () => {
    const repo = new InMemoryContentRepository({
      version: 2,
      items: [["sword", sword], ["potion", potion]],
      merchants: [["smith", { name: "Ferreiro", items: ["sword"] }]],
    });
    const { app } = await buildTestApp({ content: repo });
    const res = await app.inject({ method: "GET", url: "/content" });
    expect(res.statusCode).toBe(200);
    const body = res.json();
    expect(body.version).toBe(2);
    expect(Object.keys(body.items)).toEqual(["sword", "potion"]);
    expect(body.items.potion).toEqual(potion);
    expect(body.merchants).toEqual({ smith: { name: "Ferreiro", items: ["sword"] } });
    await app.close();
  });
});
