import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { STAMINA_RULES } from "../src/modules/stamina/stamina-rules.js";
import { refill } from "../src/modules/stamina/stamina.service.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const { free, costs } = STAMINA_RULES;
const POINT = free.secondsPerPoint * 1000;

describe("stamina", () => {
  it("comes back with time, up to the plan's limit", () => {
    const saved = { points: 10, updatedAt: new Date(0), potionDay: null };
    expect(refill(saved, free, POINT * 2.5)).toEqual({ points: 12, updatedAt: new Date(POINT * 2), potionDay: null });
    expect(refill(saved, free, POINT * 500).points).toBe(free.max);
    // The site's own number counts as full.
    expect(refill({ points: 2520, updatedAt: new Date(0), potionDay: null }, free, 1).points).toBe(free.max);
  });

  it("pays for hunts and training, refuses without enough, and keeps the clock running", async () => {
    let now = 7_000_000;
    ({ app } = await buildTestApp({ clock: () => now }));
    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "stamina@example.com", password: "senha123", name: "Fabio", character: { name: "Cansado", vocation: "Knight" } },
    });
    const headers = { authorization: `Bearer ${reg.json().token}` };
    const id = (await app.inject({ method: "GET", url: "/players", headers })).json().items[0].id as number;
    const stamina = async () => (await app.inject({ method: "GET", url: `/players/${id}/stamina`, headers })).json();
    const post = (path: string) => app.inject({ method: "POST", url: `/players/${id}/${path}`, headers, payload: {} });

    expect(await stamina()).toEqual({ current: 30, max: 30, secondsPerPoint: free.secondsPerPoint, nextIn: 0, costs, potion: { points: 10, available: true } });
    expect((await post("training/start")).json().stamina.current).toBe(20);
    // A hunt refused for another reason takes nothing.
    expect((await post("stages/dark_forest/start")).json().error).toBe("TRAINING_ACTIVE");
    expect((await stamina()).current).toBe(20);
    await post("training/claim");
    for (let i = 0; i < 4; i++) expect((await post("stages/dark_forest/start")).statusCode).toBe(201);
    const refused = await post("stages/dark_forest/start");
    expect([refused.statusCode, refused.json().error]).toEqual([422, "NOT_ENOUGH_STAMINA"]);
    // Refused training doesn't start either.
    expect((await post("training/start")).json().error).toBe("NOT_ENOUGH_STAMINA");
    expect((await app.inject({ method: "GET", url: `/players/${id}/training`, headers })).json().training).toBe(false);

    now += 5 * POINT + 60_000;
    expect(await stamina()).toMatchObject({ current: 5, nextIn: free.secondsPerPoint - 60 });
    expect((await post("stages/dark_forest/start")).statusCode).toBe(201);
    expect(await stamina()).toMatchObject({ current: 0, nextIn: free.secondsPerPoint - 60 });
  });
});
