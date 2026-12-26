import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { activeEvents, eventBonuses, upcomingEvents } from "../src/modules/events/timed-events.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });
/** A UTC moment from a Brasília date and hour (UTC-3). */
const brt = (y: number, m: number, d: number, h: number, min = 0) => Date.UTC(y, m - 1, d, h + 3, min);

describe("timed events", () => {
  it("knows when each event runs, in Brasília time", () => {
    // Friday 18 Dec 2026, 20:30 in Brasília: golden hour only.
    expect(activeEvents(brt(2026, 12, 18, 20, 30)).map((e) => e.key)).toEqual(["hora_dourada"]);
    expect(activeEvents(brt(2026, 12, 18, 21, 0)).map((e) => e.key)).toEqual(["invasao_noite"]);
    expect(activeEvents(brt(2026, 12, 18, 22, 0))).toEqual([]);
    // Saturday 15:00: gem rain; Saturday 20:10: golden hour.
    expect(activeEvents(brt(2026, 12, 19, 15)).map((e) => e.key)).toEqual(["chuva_de_ouro"]);
    expect(eventBonuses(brt(2026, 12, 19, 15))).toEqual({ experienceMultiplier: 1, goldMultiplier: 1.5, events: ["chuva_de_ouro"] });
    expect(eventBonuses(brt(2026, 12, 19, 20, 10)).experienceMultiplier).toBe(1.5);

    // Friday 10:00: invasion at noon, golden hour at 20:00, invasion at 21:00, gem rain tomorrow at 14:00.
    const next = upcomingEvents(brt(2026, 12, 18, 10));
    expect(next.map((e) => [e.key, e.startsAt.toISOString()])).toEqual([
      ["invasao_meio_dia", "2026-12-18T15:00:00.000Z"],
      ["hora_dourada", "2026-12-18T23:00:00.000Z"],
      ["invasao_noite", "2026-12-19T00:00:00.000Z"],
      ["chuva_de_ouro", "2026-12-19T17:00:00.000Z"],
    ]);
  });

  it("pays more experience in the golden hour and lists events on /events", async () => {
    let now = brt(2026, 12, 18, 20, 15);
    ({ app } = await buildTestApp({ clock: () => now }));
    const events = (await app.inject({ method: "GET", url: "/events" })).json();
    expect(events.active.map((e: { key: string }) => e.key)).toEqual(["hora_dourada"]);
    expect(events.timezone).toBe("America/Sao_Paulo");
    expect(events.active[0].when).toBe("até 21:00");
    expect(events.upcoming.map((e: { when: string }) => e.when)).toEqual(["hoje às 21:00", "amanhã às 12:00", "amanhã às 14:00", "amanhã às 20:00"]);

    const reg = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email: "evento@example.com", password: "senha123", name: "Fabio", character: { name: "Dourada", vocation: "Knight" } },
    });
    const token = reg.json().token as string;
    const playerId = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
    const run = async () => {
      const started = (await app.inject({ method: "POST", url: `/players/${playerId}/stages/dark_forest/start`, headers: auth(token), payload: {} })).json();
      now += 120_000;
      return (await app.inject({
        method: "POST", url: `/players/${playerId}/stages/dark_forest/runs`, headers: auth(token),
        payload: { runId: started.runId, cleared: true, kills: 40 },
      })).json();
    };
    const golden = await run();
    expect(golden.events).toEqual(["hora_dourada"]);
    now = brt(2026, 12, 18, 22);
    const normal = await run();
    expect(normal.events).toEqual([]);
    expect(golden.experience.gained).toBe(Math.round(normal.experience.gained * 1.5));
  });
});
