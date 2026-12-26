import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { bestRarityAt, gainsOf, paceOf } from "../src/modules/idle-training/idle-training-rules.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const HOUR = 3_600_000;

function swords() {
  const sword = { name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 1, sell: 1, desc: "", attack: 8, durability: 40 };
  return new InMemoryContentRepository({ version: 1, items: [["sword_short", sword as never]], merchants: [] });
}

describe("idle training", () => {
  it("pays by the hour, nothing before the minimum and no more after the cap", () => {
    const training = (ms: number) => gainsOf(ms, paceOf(null));
    expect(training(5 * 60_000)).toEqual({ training: 0, experience: 0, gold: 0, kills: 0 });
    expect(training(HOUR)).toEqual({ training: 5, experience: 0, gold: 0, kills: 0 });
    expect(training(30 * HOUR)).toEqual({ training: 60, experience: 0, gold: 0, kills: 0 });
  });

  it("pays more in the harder stages, for eight hours", () => {
    const night = (level: number) => gainsOf(30 * HOUR, paceOf(level));
    expect(night(1)).toEqual({ training: 0, experience: 36, gold: 80, kills: 160 });
    expect(night(60)).toEqual({ training: 0, experience: 89, gold: 198, kills: 160 });
    expect(night(130)).toEqual({ training: 0, experience: 152, gold: 338, kills: 160 });
  });

  it("keeps the best pieces for the higher stages", async () => {
    expect([1, 19, 20, 50, 99, 100, 130].map(bestRarityAt)).toEqual(["uncommon", "uncommon", "rare", "epic", "epic", "legendary", "legendary"]);
    const built = await buildTestApp({ lootRoll: (max) => max - 1, content: swords() });
    ({ app } = built);
    const best = async (rarity?: "rare") => (await built.loot.rollLoot({ id: "x", levelRequired: 1 }, 0, rarity)).drops[0]!.quality!.rarity;
    expect([await best("rare"), await best()]).toEqual(["rare", "legendary"]);
  });

  it("trains, blocks hunting meanwhile and gives the training points once", async () => {
    let now = 7_000_000;
    ({ app } = await buildTestApp({ clock: () => now }));
    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "treino@example.com", password: "senha123", name: "Fabio", character: { name: "Parado", vocation: "Knight" } },
    });
    const token = reg.json().token as string;
    const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    const base = `/players/${playerId}/training`;

    expect((await app.inject({ method: "GET", url: base, headers: auth(token) })).json().training).toBe(false);
    expect((await app.inject({ method: "POST", url: `${base}/claim`, headers: auth(token) })).statusCode).toBe(409);
    const started = await app.inject({ method: "POST", url: `${base}/start`, headers: auth(token) });
    expect(started.statusCode).toBe(201);
    expect((await app.inject({ method: "POST", url: `${base}/start`, headers: auth(token) })).statusCode).toBe(409);

    const hunt = await app.inject({ method: "POST", url: `/players/${playerId}/stages/dark_forest/start`, headers: auth(token), payload: {} });
    expect(hunt.statusCode).toBe(422);
    expect(hunt.json().error).toBe("TRAINING_ACTIVE");

    now += 2 * HOUR;
    const status = (await app.inject({ method: "GET", url: base, headers: auth(token) })).json();
    expect([status.training, status.trainingReady]).toEqual([true, 10]);
    const claim = await app.inject({ method: "POST", url: `${base}/claim`, headers: auth(token) });
    expect(claim.statusCode).toBe(200);
    expect(claim.json().training).toEqual({ gained: 10, points: 10 });
    // The camp makes nobody grow in level.
    expect(claim.json().experience).toEqual({ gained: 0, level: 1, experience: 0, levelsGained: 0 });
    expect((await app.inject({ method: "POST", url: `${base}/claim`, headers: auth(token) })).statusCode).toBe(409);
    expect((await app.inject({ method: "POST", url: `/players/${playerId}/stages/dark_forest/start`, headers: auth(token), payload: {} })).statusCode).toBe(201);
  });

  async function hunter(name: string) {
    let now = 7_000_000;
    const built = await buildTestApp({ startLevel: 30, clock: () => now, lootRoll: () => 0, content: swords() });
    ({ app } = built);
    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: `${name}@example.com`, password: "senha123", name, character: { name, vocation: "Knight" } },
    });
    const headers = auth(reg.json().token as string);
    const id = (await app.inject({ method: "GET", url: "/players", headers })).json().items[0].id as number;
    built.itemsRepo.byPlayer.set(id, { slots: 20, bag: [], equipment: { weapon: "sword_short" }, ammo: 0 });
    const call = (method: "GET" | "POST", path: string, payload?: object) => app.inject({ method, url: `/players/${id}${path}`, headers, payload });
    return { ...built, id, call, pass: (ms: number) => { now += ms; } };
  }

  it("hunts offline in a stage: experience, gold, drops and one use of the gear, never the boss", async () => {
    const { call, pass } = await hunter("cacador");
    const goldBefore = (await call("GET", "/gold")).json().gold as number;
    const started = await call("POST", "/training/start", { stageId: "dark_forest" });
    expect(started.statusCode).toBe(201);
    expect(started.json()).toMatchObject({ training: true, stageId: "dark_forest", stamina: { current: 25 } });

    pass(3 * HOUR);
    expect((await call("GET", "/training")).json()).toMatchObject({ experienceReady: 13, goldReady: 30 });
    const claim = (await call("POST", "/training/claim")).json();
    // The lowest roll drops an item every 24 monsters: two in sixty.
    expect(claim).toMatchObject({ stageId: "dark_forest", kills: 60, experience: { gained: 13 }, gold: { gained: 30, balance: goldBefore + 30 } });
    expect(claim.loot).toHaveLength(2);
    expect(claim.gear.wear).toEqual([{ itemKey: "sword_short", usesLeft: 39 }]);
    expect((await call("POST", "/training/claim")).statusCode).toBe(409);
    // It is no run of the stage: no clear, no ranking.
    expect((await call("GET", "/stages")).json().items).toEqual([]);
  });

  it("trains or hunts, never both, and asks for the level of the stage", async () => {
    const { call, pass } = await hunter("ocupado");
    const tooStrong = await call("POST", "/training/start", { stageId: "poison_swamp" });
    expect(tooStrong.json().error).toBe("LEVEL_TOO_LOW");
    expect((await call("GET", "/stamina")).json().current).toBe(30);

    await call("POST", "/training/start", { stageId: "dark_forest" });
    for (const body of [{}, { stageId: "dark_forest" }]) {
      expect((await call("POST", "/training/start", body)).json().error).toBe("TRAINING_ACTIVE");
    }
    expect((await call("POST", "/stages/dark_forest/start", {})).json().error).toBe("TRAINING_ACTIVE");

    // Too soon: nothing earned, nothing worn.
    pass(60_000);
    const early = (await call("POST", "/training/claim")).json();
    expect(early).toMatchObject({ kills: 0, experience: { gained: 0 } });
    expect(early.gear).toBeUndefined();
    expect((await call("POST", "/training/start")).json()).toMatchObject({ training: true, stageId: null });
  });
});
