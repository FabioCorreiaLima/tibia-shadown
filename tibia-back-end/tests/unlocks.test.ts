import type { FastifyInstance } from "fastify";
import { afterEach, describe, expect, it } from "vitest";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { UNLOCK_RULES } from "../src/modules/players/unlock-rules.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const TORCH = { name: "Tocha", type: "tool", slot: "", rarity: "common", level: 1, vocations: [], price: 2, sell: 1, desc: "", stack: 20 };

async function setup() {
  const t = await buildTestApp({ content: new InMemoryContentRepository({ version: 1, items: [["torch", TORCH as never]], merchants: [] }) });
  app = t.app;
  const character = async (name: string) => {
    const made = (await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: `${name.toLowerCase()}@example.com`, password: "senha123", character: { name, vocation: "Knight" } },
    })).json();
    const id = made.player.id as number;
    const headers = { authorization: `Bearer ${made.token}` };
    await t.itemsRepo.update(id, (it) => { it.bag = [{ id: "torch", qty: 10 }]; });
    return {
      id, headers,
      post: (path: string, payload?: object) => app.inject({ method: "POST", url: `/players/${id}${path}`, headers, payload }),
      setLevel: (level: number) => { t.playerRepo.players.find((p) => p.id === id)!.level = level; },
    };
  };
  return { ...t, character };
}

describe("what each level opens", () => {
  it("is told with the characters", async () => {
    const { character } = await setup();
    const ana = await character("Ana");
    expect((await app.inject({ url: "/players", headers: ana.headers })).json().unlocks).toEqual({ market: 10, duel: 10, guild: 20, offlineHunt: 30 });
  });

  it("refuses one level below and lets in at the level", async () => {
    const { character } = await setup();
    const [ana, bia] = [await character("Ana"), await character("Bia")];
    bia.setLevel(UNLOCK_RULES.guild);
    const guildId = (await bia.post("/guild", { name: "Lobos" })).json().guild.id;
    const sale = { item: "torch", quantity: 1, price: 5, currency: "gems" };
    const offer = (await bia.post("/market", sale)).json().listing.id;
    for (const [what, path, payload, code] of [
      ["market", "/market", sale, "MARKET_LEVEL"],
      ["market", `/market/${offer}/buy`, undefined, "MARKET_LEVEL"],
      ["guild", "/guild/requests", { guildId }, "GUILD_LEVEL"],
      ["offlineHunt", "/training/start", { stageId: "dark_forest" }, "OFFLINE_HUNT_LEVEL"],
    ] as const) {
      ana.setLevel(UNLOCK_RULES[what] - 1);
      const refused = await ana.post(path, payload);
      expect([path, refused.statusCode, refused.json().error]).toEqual([path, 422, code]);
      ana.setLevel(UNLOCK_RULES[what]);
      expect([path, (await ana.post(path, payload)).json().error]).toEqual([path, undefined]);
    }
  });

  it("keeps founding a guild for level 20 and takes no gems before", async () => {
    const { character } = await setup();
    const ana = await character("Ana");
    ana.setLevel(UNLOCK_RULES.guild - 1);
    const gems = async () => (await app.inject({ url: `/players/${ana.id}/gems`, headers: ana.headers })).json().gems;
    const before = await gems();
    expect((await ana.post("/guild", { name: "Lobos" })).json().error).toBe("GUILD_LEVEL");
    expect(await gems()).toBe(before);
  });

  it("leaves duels for level 10", async () => {
    const { character, duels } = await setup();
    const [ana, bia] = [await character("Ana"), await character("Bia")];
    await expect(duels.fight(ana.id, bia.id)).rejects.toMatchObject({ code: "DUEL_LEVEL" });
    for (const p of [ana, bia]) p.setLevel(UNLOCK_RULES.duel);
    expect((await duels.fight(ana.id, bia.id)).id).toBeGreaterThan(0);
  });

  it("never holds what is already under way: an offer taken back, training at level 1", async () => {
    const { character } = await setup();
    const ana = await character("Ana");
    ana.setLevel(UNLOCK_RULES.market);
    const offer = (await ana.post("/market", { item: "torch", quantity: 1, price: 5, currency: "gold" })).json().listing.id;
    ana.setLevel(1);
    expect((await ana.post(`/market/${offer}/cancel`)).statusCode).toBe(200);
    expect((await ana.post("/training/start")).json().training).toBe(true);
  });
});
