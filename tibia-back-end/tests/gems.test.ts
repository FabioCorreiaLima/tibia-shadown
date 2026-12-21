import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { GEM_RULES } from "../src/modules/gems/gem.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

async function newCharacter(email: string) {
  const res = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email, password: "senha123", name: "Fabio", character: { name: email.split("@")[0]!.replace(/[^a-z]/g, "").padEnd(4, "a"), vocation: "Knight" } },
  });
  expect(res.statusCode).toBe(201);
  const body = res.json();
  const players = await app.inject({ method: "GET", url: "/players", headers: auth(body.token) });
  return { token: body.token as string, playerId: players.json().items[0].id as number };
}

describe("gems", () => {
  it("starts every account with the welcome gems, once", async () => {
    ({ app } = await buildTestApp());
    const { token, playerId } = await newCharacter("gema@example.com");
    for (let i = 0; i < 2; i++) {
      const res = await app.inject({ method: "GET", url: `/players/${playerId}/gems`, headers: auth(token) });
      expect(res.statusCode).toBe(200);
      expect(res.json()).toEqual({ gems: GEM_RULES.welcome, reviveCost: GEM_RULES.revive });
    }
    const other = await newCharacter("outra@example.com");
    const stolen = await app.inject({ method: "GET", url: `/players/${playerId}/gems`, headers: auth(other.token) });
    expect([403, 404]).toContain(stolen.statusCode);
  });

  it("shares one balance between the characters of an account, with a single welcome", async () => {
    const built = await buildTestApp();
    app = built.app;
    const { token, playerId } = await newCharacter("conta@example.com");
    const made = await app.inject({ method: "POST", url: "/players", headers: auth(token), payload: { name: "Segundo", vocationId: 2 } });
    expect(made.statusCode).toBe(201);
    const second = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items
      .map((p: { id: number }) => p.id).find((id: number) => id !== playerId) as number;
    const gemsOf = async (id: number) => (await app.inject({ method: "GET", url: `/players/${id}/gems`, headers: auth(token) })).json().gems;
    expect(await gemsOf(playerId)).toBe(GEM_RULES.welcome);
    expect(await gemsOf(second)).toBe(GEM_RULES.welcome);
    // What one character spends, the other no longer has; a one-time change counts for each character.
    expect((await built.gemRepo.spend(second, 10, "outfit", "outfit:x")).done).toBe(true);
    expect((await built.gemRepo.spend(playerId, 5, "outfit", "outfit:x")).done).toBe(true);
    expect(await gemsOf(playerId)).toBe(GEM_RULES.welcome - 15);
  });

  it("pays for clears, more for the first clear of a stage", async () => {
    let now = 9_000_000;
    ({ app } = await buildTestApp({ clock: () => now }));
    const { token, playerId } = await newCharacter("clear@example.com");
    const base = `/players/${playerId}/stages/dark_forest`;
    const run = async (cleared: boolean, seconds: number) => {
      const runId = (await app.inject({ method: "POST", url: `${base}/start`, headers: auth(token) })).json().runId;
      now += seconds * 1000;
      const res = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId, cleared, kills: 10 } });
      expect(res.statusCode).toBe(201);
      return res.json().gems as { gained: number; balance: number };
    };
    expect(await run(false, 60)).toEqual({ gained: 0, balance: GEM_RULES.welcome });
    // Claiming a clear too early is not a clear, so it pays nothing.
    expect((await run(true, 30)).gained).toBe(0);
    const first = await run(true, 300);
    expect(first.gained).toBe(GEM_RULES.stageClear + GEM_RULES.firstClear);
    const second = await run(true, 300);
    expect(second.gained).toBe(GEM_RULES.stageClear);
    expect(second.balance).toBe(GEM_RULES.welcome + 2 * GEM_RULES.stageClear + GEM_RULES.firstClear);
  });

  it("charges a revive once per run and refuses without enough gems", async () => {
    let now = 9_000_000;
    const built = await buildTestApp({ clock: () => now });
    app = built.app;
    const { token, playerId } = await newCharacter("reviver@example.com");
    const base = `/players/${playerId}/stages/dark_forest`;
    const start = async () => (await app.inject({ method: "POST", url: `${base}/start`, headers: auth(token) })).json().runId as string;
    const revive = (runId: string, headers = auth(token)) =>
      app.inject({ method: "POST", url: `${base}/revive`, headers, payload: { runId } });

    let runId = await start();
    const paid = await revive(runId);
    expect(paid.statusCode).toBe(200);
    expect(paid.json()).toEqual({ gems: GEM_RULES.welcome - GEM_RULES.revive, spent: GEM_RULES.revive });
    expect((await revive(runId)).json().error).toBe("REVIVE_USED");

    // A run that was not started, or that ended, can't be revived.
    expect((await revive("00000000-0000-4000-8000-000000000000")).statusCode).toBe(409);
    await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId, cleared: false } });
    expect((await revive(runId)).statusCode).toBe(409);

    runId = await start();
    expect((await revive(runId)).statusCode).toBe(200);
    runId = await start();
    const broke = await revive(runId);
    expect(broke.statusCode).toBe(422);
    expect(broke.json().error).toBe("NOT_ENOUGH_GEMS");
    expect(await built.gemRepo.balance(playerId)).toBe(0);

    // Someone else can't spend this character's gems.
    const other = await newCharacter("ladrao@example.com");
    expect([403, 404]).toContain((await revive(runId, auth(other.token))).statusCode);
  });
});
