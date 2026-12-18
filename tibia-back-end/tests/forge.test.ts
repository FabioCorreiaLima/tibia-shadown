import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { InMemoryContentRepository } from "../src/modules/content/content.memory-repository.js";
import { FORGE_RULES } from "../src/modules/forge/forge.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const item = (extra: Record<string, unknown>) => ({
  name: "x", type: "sword", slot: "weapon", rarity: "common", level: 1, vocations: [], price: 1, sell: 1, desc: "", ...extra,
});

async function setup(rolls: number[]) {
  const content = new InMemoryContentRepository({
    version: 1,
    items: [["sword_rusty", item({ attack: 10 }) as never], ["potion_health", item({ type: "potion", slot: "" }) as never]],
    merchants: [],
  });
  let i = 0;
  ({ app } = await buildTestApp({ content, forgeRoll: () => rolls[i++ % rolls.length] }));
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email: "forja@example.com", password: "senha123", name: "Fabio", character: { name: "Ferreiro", vocation: "Knight" } },
  });
  const token = reg.json().token as string;
  const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
  return { token, base: `/players/${playerId}/forge` };
}

describe("forge", () => {
  it("raises the tier, spends gems on every try and keeps the tier on a failed try", async () => {
    // 0 works at any chance; 99 fails at every chance below 100.
    const { token, base } = await setup([0, 99, 0]);
    const first = (await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } })).json();
    expect([first.success, first.tier, first.spent]).toEqual([true, 1, FORGE_RULES.costs[0]]);
    expect(first.gems).toBe(30 - FORGE_RULES.costs[0]);

    const failed = (await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } })).json();
    expect([failed.success, failed.tier]).toEqual([false, 1]);
    expect(failed.gems).toBe(30 - FORGE_RULES.costs[0] - FORGE_RULES.costs[1]);

    const third = (await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } })).json();
    expect([third.success, third.tier]).toEqual([true, 2]);

    const status = (await app.inject({ method: "GET", url: base, headers: auth(token) })).json();
    expect(status.upgrades).toEqual([{ itemKey: "sword_rusty", tier: 2 }]);
    expect(status.rules.maxTier).toBe(5);
  });

  it("refuses unknown items, items that can't be forged and tries without gems", async () => {
    const { token, base } = await setup([0]);
    const unknown = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "nada" } });
    expect(unknown.statusCode).toBe(404);
    const potion = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "potion_health" } });
    expect(potion.json().error).toBe("NOT_FORGEABLE");
    // 30 welcome gems pay for +1, +2 and +3 (4 + 8 + 12 = 24); +4 costs 18.
    for (let t = 0; t < 3; t++) {
      expect((await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } })).statusCode).toBe(200);
    }
    const poor = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { item: "sword_rusty" } });
    expect(poor.statusCode).toBe(422);
    expect(poor.json().error).toBe("NOT_ENOUGH_GEMS");
    expect((await app.inject({ method: "GET", url: base, headers: auth(token) })).json().upgrades[0].tier).toBe(3);
  });
});
