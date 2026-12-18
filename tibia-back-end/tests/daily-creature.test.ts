import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { DEFAULT_DAILY_CREATURES } from "../src/modules/daily-creature/daily-creature.memory-repository.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

describe("creature of the day", () => {
  it("is the same all day for everyone and changes over the days", async () => {
    let now = Date.parse("2026-12-18T04:00:00Z");
    ({ app } = await buildTestApp({ clock: () => now }));
    const read = async () => (await app.inject({ method: "GET", url: "/daily-creature" })).json();
    const first = await read();
    expect(first.day).toBe("2026-12-18");
    expect(first.resetsAt).toBe("2026-12-19T03:00:00.000Z");
    expect(DEFAULT_DAILY_CREATURES.map((c) => c.family)).toContain(first.creature.family);
    expect(first.creature.experienceMultiplier).toBe(2);
    now += 20 * 3_600_000;
    expect((await read()).creature.family).toBe(first.creature.family);
    const seen = new Set<string>();
    for (let d = 0; d < 30; d++) {
      now = Date.parse("2027-01-01T12:00:00Z") + d * 86_400_000;
      seen.add((await read()).creature.family);
    }
    expect(seen.size).toBeGreaterThan(2);
  });
});
