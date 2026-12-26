import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { fewItems, signUp } from "./sign-up.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

describe("missions", () => {
  it("tells one chapter at a time and pays each once", async () => {
    const built = await buildTestApp({ content: fewItems() });
    ({ app } = built);
    const { id, call } = await signUp(app, "Heroina");
    const claim = (key: string) => call("POST", `/quests/${key}/claim`);
    expect((await call("GET", "/quests")).json()).toMatchObject({ done: 0, progress: 0, chapters: [{ key: "first", amount: 50 }, { key: "second" }] });
    expect((await claim("first")).json().error).toBe("QUEST_NOT_DONE");
    expect((await claim("second")).json().error).toBe("QUEST_NOT_CURRENT");
    expect((await claim("nothing")).json().error).toBe("QUEST_NOT_FOUND");

    await built.bestiaryRepo.add(id, new Map([["skeleton", 80]]));
    expect((await call("GET", "/quests")).json().progress).toBe(50);
    const gold = (await call("GET", "/gold")).json().gold as number;
    const paid = (await claim("first")).json();
    expect(paid).toMatchObject({ claimed: "first", gold: gold + 100, training: { gained: 15, points: 15 }, experience: { gained: 20 }, quests: { done: 1, progress: 0 } });
    expect(paid.items.bag.filter((i: { id: string }) => i.id === "potion_health").length).toBeGreaterThan(0);
    expect((await claim("first")).json().error).toBe("QUEST_NOT_CURRENT");

    // A win before the chapter opened counts for it.
    await built.stageRepo.recordRun(id, "dark_forest", { cleared: true, timeSeconds: 300, score: 1, kills: 1, experienceGained: 0, goldGained: 0 }, 0);
    expect((await claim("second")).json()).toMatchObject({ items: null, quests: { done: 2, progress: 0 } });
    expect((await claim("second")).json().error).toBe("QUEST_NOT_CURRENT");
  });

  it("keeps the prize waiting when the bag is full", async () => {
    const built = await buildTestApp({ content: fewItems() });
    ({ app } = built);
    const { id, call } = await signUp(app, "Cheia");
    await built.bestiaryRepo.add(id, new Map([["skeleton", 50]]));
    built.itemsRepo.byPlayer.set(id, { slots: 2, bag: [{ id: "sword_a", qty: 1 }, { id: "sword_a", qty: 1 }], equipment: {}, ammo: 0 });
    expect((await call("POST", "/quests/first/claim")).json().error).toBe("BAG_FULL");
    expect((await call("GET", "/quests")).json().done).toBe(0);
    expect((await call("GET", "/skills")).json().points).toBe(0);
  });
});
