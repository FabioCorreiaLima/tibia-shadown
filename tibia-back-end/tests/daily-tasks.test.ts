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

type Task = { key: string; kind: string; target: number; progress: number; rewardGems: number; done: boolean; claimed: boolean };

describe("daily tasks", () => {
  it("draws three tasks a day for the character's level and keeps them all day", async () => {
    let now = Date.parse("2026-12-18T12:00:00Z");
    ({ app } = await buildTestApp({ clock: () => now }));
    const { token, playerId } = await newCharacter("tarefa@example.com");
    const read = async () => (await app.inject({ method: "GET", url: `/players/${playerId}/daily-tasks`, headers: auth(token) })).json();
    const first = await read();
    expect(first.day).toBe("2026-12-18");
    expect(first.resetsAt).toBe("2026-12-19T03:00:00.000Z");
    expect(first.tasks).toHaveLength(3);
    // A new character is level 1, so only level-1 tasks can come.
    for (const t of first.tasks as Task[]) expect(["hunt_50", "clear_1", "runs_2"]).toContain(t.key);
    now += 3_600_000;
    expect((await read()).tasks.map((t: Task) => t.key)).toEqual(first.tasks.map((t: Task) => t.key));
    // After midnight in Brasília it is a new day with fresh progress.
    now = Date.parse("2026-12-19T03:00:01Z");
    const next = await read();
    expect(next.day).toBe("2026-12-19");
    expect((next.tasks as Task[]).every((t) => t.progress === 0)).toBe(true);
    const other = await newCharacter("outro@example.com");
    const stolen = await app.inject({ method: "GET", url: `/players/${playerId}/daily-tasks`, headers: auth(other.token) });
    expect([403, 404]).toContain(stolen.statusCode);
  });

  it("counts runs, pays a finished task once and refuses unfinished ones", async () => {
    let now = Date.parse("2026-12-18T12:00:00Z");
    ({ app } = await buildTestApp({ clock: () => now }));
    const { token, playerId } = await newCharacter("caca@example.com");
    const tasksUrl = `/players/${playerId}/daily-tasks`;
    await app.inject({ method: "GET", url: tasksUrl, headers: auth(token) });
    const base = `/players/${playerId}/stages/dark_forest`;
    for (let i = 0; i < 2; i++) {
      const runId = (await app.inject({ method: "POST", url: `${base}/start`, headers: auth(token) })).json().runId;
      now += 300_000;
      const res = await app.inject({ method: "POST", url: `${base}/runs`, headers: auth(token), payload: { runId, cleared: true, kills: 30 } });
      expect(res.statusCode).toBe(201);
    }
    const tasks = (await app.inject({ method: "GET", url: tasksUrl, headers: auth(token) })).json().tasks as Task[];
    const expected: Record<string, number> = { hunt_50: 50, clear_1: 1, runs_2: 2 };
    for (const t of tasks) {
      expect(t.progress).toBe(expected[t.key]);
      expect(t.done).toBe(true);
    }
    const wallet = async () => (await app.inject({ method: "GET", url: `/players/${playerId}/gems`, headers: auth(token) })).json().gems as number;
    const before = await wallet();
    const task = tasks[0]!;
    const claim = await app.inject({ method: "POST", url: `${tasksUrl}/${task.key}/claim`, headers: auth(token) });
    expect(claim.statusCode).toBe(200);
    expect(claim.json().gained).toBe(task.rewardGems);
    expect(await wallet()).toBe(before + task.rewardGems);
    const again = await app.inject({ method: "POST", url: `${tasksUrl}/${task.key}/claim`, headers: auth(token) });
    expect(again.statusCode).toBe(409);
    const notToday = await app.inject({ method: "POST", url: `${tasksUrl}/hunt_400/claim`, headers: auth(token) });
    expect(notToday.statusCode).toBe(422);
    const unknown = await app.inject({ method: "POST", url: `${tasksUrl}/nao_existe/claim`, headers: auth(token) });
    expect(unknown.statusCode).toBe(404);
    expect(GEM_RULES.welcome).toBeGreaterThan(0);
  });

  it("refuses a task that is not finished yet", async () => {
    const now = Date.parse("2026-12-18T12:00:00Z");
    ({ app } = await buildTestApp({ clock: () => now }));
    const { token, playerId } = await newCharacter("cedo@example.com");
    const tasks = (await app.inject({ method: "GET", url: `/players/${playerId}/daily-tasks`, headers: auth(token) })).json().tasks as Task[];
    const res = await app.inject({ method: "POST", url: `/players/${playerId}/daily-tasks/${tasks[0]!.key}/claim`, headers: auth(token) });
    expect(res.statusCode).toBe(422);
    expect(res.json().code ?? res.json().error).toBeTruthy();
  });
});
