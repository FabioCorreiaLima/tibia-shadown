import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { IDLE_TRAINING_RULES, idleExperience } from "../src/modules/idle-training/idle-training.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
const HOUR = 3_600_000;

describe("idle training", () => {
  it("pays by the hour, nothing before the minimum and no more after the cap", () => {
    expect(idleExperience(5 * 60_000)).toBe(0);
    expect(idleExperience(HOUR)).toBe(IDLE_TRAINING_RULES.experiencePerHour);
    expect(idleExperience(30 * HOUR)).toBe(IDLE_TRAINING_RULES.experiencePerHour * IDLE_TRAINING_RULES.maxHours);
  });

  it("trains, blocks hunting meanwhile and gives the experience once", async () => {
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
    expect([status.training, status.experienceReady]).toEqual([true, 12]);
    const claim = await app.inject({ method: "POST", url: `${base}/claim`, headers: auth(token) });
    expect(claim.statusCode).toBe(200);
    // 12 experience: level 1 needs 5, level 2 needs 10, so level 2 with 7.
    expect(claim.json().experience).toEqual({ gained: 12, level: 2, experience: 7, levelsGained: 1 });
    expect((await app.inject({ method: "POST", url: `${base}/claim`, headers: auth(token) })).statusCode).toBe(409);
    expect((await app.inject({ method: "POST", url: `/players/${playerId}/stages/dark_forest/start`, headers: auth(token), payload: {} })).statusCode).toBe(201);
  });
});
