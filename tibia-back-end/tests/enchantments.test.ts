import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { ENCHANTMENT_RULES } from "../src/modules/enchantments/enchantment.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const HOUR = 3_600_000;

describe("enchantments", () => {
  it("charges gold, runs for hours, adds up to the cap and then ends", async () => {
    let now = 9_000_000;
    const test = await buildTestApp({ clock: () => now });
    app = test.app;
    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "encanto@example.com", password: "senha123", name: "Fabio", character: { name: "Encantado", vocation: "Sorcerer" } },
    });
    const token = reg.json().token as string;
    const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    const base = `/players/${playerId}/enchantments`;
    const poor = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { kind: "lamina_ardente" } });
    expect(poor.json().error).toBe("NOT_ENOUGH_GOLD");
    await test.gold.grant(playerId, 1000, "from_save", "test");
    const cost = ENCHANTMENT_RULES.kinds.lamina_ardente.cost;

    expect((await app.inject({ method: "GET", url: base, headers: auth(token) })).json().active).toEqual([]);
    expect((await app.inject({ method: "POST", url: base, headers: auth(token), payload: { kind: "nada" } })).statusCode).toBe(404);

    const first = (await app.inject({ method: "POST", url: base, headers: auth(token), payload: { kind: "lamina_ardente" } })).json();
    expect([first.spent, first.gold]).toEqual([cost, 1000 - cost]);
    expect(first.active[0].secondsLeft).toBe(6 * 3600);

    now += 1000;
    const second = (await app.inject({ method: "POST", url: base, headers: auth(token), payload: { kind: "lamina_ardente" } })).json();
    expect(second.active[0].secondsLeft).toBe(12 * 3600 - 1);
    now += 1000;
    const full = await app.inject({ method: "POST", url: base, headers: auth(token), payload: { kind: "lamina_ardente" } });
    expect(full.json().error).toBe("ENCHANTMENT_FULL");

    now += 13 * HOUR;
    expect((await app.inject({ method: "GET", url: base, headers: auth(token) })).json().active).toEqual([]);
  });
});
