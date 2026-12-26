import { describe, expect, it } from "vitest";
import type { Player } from "../src/modules/players/player.types.js";
import type { StageService } from "../src/modules/stages/stage.service.js";
import { GameWorld } from "../src/realtime/game-world.js";
import type { Connection } from "../src/realtime/session.js";
import { silentLog } from "../src/shared/log.js";
import { TOWN_LAYOUT } from "../src/realtime/town-map.js";

const player = (id: number) => ({ id, accountId: id, name: `P${id}`, vocationName: "Knight", outfitName: "", level: 1 }) as Player;

function connection() {
  const got: { t: string; [k: string]: unknown }[] = [];
  const conn = {
    got, behind: false, closedWith: 0,
    send: (m: object) => void conn.sendText(JSON.stringify(m)),
    sendText: (text: string, skippable = false) => {
      if (skippable && conn.behind) return false;
      got.push(JSON.parse(text));
      return true;
    },
    close: (code: number) => { conn.closedWith = code; },
    of: (t: string) => got.filter((m) => m.t === t),
  };
  return conn satisfies Connection as typeof conn;
}

function town(stages: Partial<StageService> = {}) {
  let now = Date.UTC(2026, 11, 18, 18, 0);
  const world = new GameWorld({ stages: stages as StageService, now: () => now, log: silentLog });
  const [a, b] = [connection(), connection()];
  world.join(player(1), a);
  world.join(player(2), b);
  return { world, a, b, pass: (ms: number) => { now += ms; } };
}
const [SPAWN_X, SPAWN_Y] = TOWN_LAYOUT.spawn;
const step = (x: number) => ({ t: "move", x, y: SPAWN_Y, dir: "left", anim: "walk" }) as const;

describe("game world", () => {
  it("sends positions only when someone moved, and never one's own", async () => {
    const { world, a, b, pass } = town();
    world.tick();
    expect(a.of("state")).toHaveLength(0);
    pass(200);
    await world.handle(1, step(SPAWN_X - 10));
    world.tick();
    world.tick();
    expect(b.of("state")).toHaveLength(1);
    expect(b.of("state")[0]!.players).toEqual([expect.objectContaining({ id: 1, x: SPAWN_X - 10 })]);
    expect(a.of("state")[0]!.players).toEqual([expect.objectContaining({ id: 2 })]);
  });

  it("hides who trains or hunts offline until they come back, and lets them watch", async () => {
    const { world, a, b, pass } = town();
    world.setAway(2, true);
    expect(a.of("left")).toEqual([{ t: "left", id: 2 }]);
    pass(200);
    await world.handle(2, step(SPAWN_X + 10));
    await world.handle(1, step(SPAWN_X - 10));
    world.tick();
    expect(a.of("state")[0]!.players).toEqual([]);
    expect(b.of("state")[0]!.players).toEqual([expect.objectContaining({ id: 1 })]);
    await world.handle(1, { t: "duel_invite", to: 2, arena: false });
    expect(b.of("duel_invited")).toHaveLength(0);

    // Somebody new sees nobody away, and arriving away tells nobody.
    const [c, d] = [connection(), connection()];
    world.join(player(3), c);
    expect(c.of("welcome")[0]!.players).toEqual([expect.objectContaining({ id: 1 })]);
    world.join(player(4), d, true);
    expect(a.of("joined").map((m) => (m.player as { id: number }).id)).toEqual([2, 3]);

    world.setAway(2, false);
    world.setAway(2, false);
    expect(a.of("joined").map((m) => (m.player as { id: number }).id)).toEqual([2, 3, 2]);
    expect(a.of("joined").at(-1)!.player).toMatchObject({ x: SPAWN_X });
  });

  it("sends the positions a slow connection missed once it catches up", async () => {
    const { world, a, b, pass } = town();
    b.behind = true;
    pass(200);
    await world.handle(1, step(SPAWN_X - 10));
    world.tick();
    expect(b.of("state")).toHaveLength(0);
    b.behind = false;
    world.tick();
    expect(b.of("state")).toHaveLength(1);
    expect(a.of("state")).toHaveLength(1);
  });

  it("lets no one go faster by sending many small moves", async () => {
    const { world, a, b, pass } = town();
    let x: number = SPAWN_X;
    for (let i = 0; i < 40; i++) {
      pass(40);
      await world.handle(1, step((x -= 20)));
    }
    // 1.6 s at the top speed, with the slack given once: far less than the 800 px asked for.
    expect(a.of("correction").length).toBeGreaterThan(0);
    world.tick();
    const seen = (b.of("state").at(-1)!.players as { x: number }[])[0]!.x;
    expect(SPAWN_X - seen).toBeLessThanOrEqual(world.rules.maxSpeed * 1.6 + world.rules.moveSlack);
  });

  it("waits for what is being saved before it stops", async () => {
    let finish = () => {};
    const { world, a } = town({
      enterOnline: async () => ({ runId: "r", loot: { drops: [], boss: null } }) as never,
      finishRun: () => new Promise((_, reject) => { finish = () => reject(new Error("saved")); }),
    });
    await world.handle(1, { t: "enter_stage", stageId: "dark_forest", danger: 0 });
    void world.handle(1, { t: "stage_result", cleared: true, kills: 1, fortune: 0, monsters: {} });
    await new Promise((r) => setTimeout(r));
    let stopped = false;
    const stop = world.stop().then(() => { stopped = true; });
    await new Promise((r) => setTimeout(r, 10));
    expect(a.closedWith).toBe(1001);
    expect(stopped).toBe(false);
    finish();
    await stop;
    expect(stopped).toBe(true);
  });

  it("keeps the run of who disconnects, and never shows them in town again", async () => {
    let finish = () => {};
    let left = 0;
    const { world, a, b } = town({
      enterOnline: async () => ({ runId: "r", loot: {} }) as never,
      finishRun: () => new Promise((resolve) => { finish = () => resolve({ experience: { level: 1 } } as never); }),
      leaveRun: async () => { left++; },
    });
    await world.handle(1, { t: "enter_stage", stageId: "dark_forest", danger: 0 });
    const result = world.handle(1, { t: "stage_result", cleared: true, kills: 1, fortune: 0, monsters: {} });
    const leave = world.handle(1, { t: "leave_stage" });
    await new Promise((r) => setTimeout(r));
    world.leave(1, a);
    b.got.length = 0;
    finish();
    await Promise.all([result, leave]);
    expect(b.got).toEqual([]);
    expect(left).toBe(0);
  });

  it("slows down who keeps entering and leaving a stage", async () => {
    let entries = 0;
    const { world, a } = town({
      enterOnline: async () => { entries++; return { runId: "r", loot: {} } as never; },
      leaveRun: async () => {},
    });
    for (let i = 0; i < 8; i++) {
      await world.handle(1, { t: "enter_stage", stageId: "dark_forest", danger: 0 });
      await world.handle(1, { t: "leave_stage" });
    }
    expect(entries).toBe(6);
    expect(a.of("error")[0]).toMatchObject({ code: "ENTER_TOO_FAST" });
  });

  it("closes the connections of an account whose password changed", () => {
    const { world, a, b } = town();
    world.signOut(1);
    expect(a.closedWith).toBe(4001);
    expect(b.closedWith).toBe(0);
    expect(b.of("left")).toEqual([{ t: "left", id: 1 }]);
  });

  it("goes on with the rest of a tick when one part of it fails, without filling the log", async () => {
    let now = Date.UTC(2026, 11, 18, 18, 0);
    const errors: object[] = [];
    const world = new GameWorld({ stages: {} as StageService, now: () => now, log: { error: (data) => void errors.push(data) } });
    const [a, b] = [connection(), connection()];
    world.join(player(1), a);
    world.join(player(2), b);
    (world as unknown as { raid: { tick(): void } }).raid.tick = () => { throw new Error("oops"); };
    now += 200;
    await world.handle(1, step(SPAWN_X - 10));
    for (let i = 0; i < 20; i++) world.tick();
    expect(b.of("state")).toHaveLength(1);
    expect(errors).toHaveLength(5);
    expect(errors[0]).toMatchObject({ part: "raid" });
  });

  it("takes one action of a character to the database at a time and refuses a pile of them", async () => {
    let [running, most, calls] = [0, 0, 0];
    const { world, a } = town({
      enterOnline: (async () => {
        calls++;
        most = Math.max(most, ++running);
        await new Promise((r) => setTimeout(r));
        running--;
        throw new Error("closed");
      }) as unknown as StageService["enterOnline"],
    });
    const enter = { t: "enter_stage", stageId: "dark_forest", danger: 0 } as const;
    await Promise.all(Array.from({ length: 30 }, () => world.handle(1, enter)));
    expect([most, calls]).toEqual([1, 6]);
    expect(a.of("error").filter((m) => m.code === "TOO_MANY_ACTIONS")).toHaveLength(20);
    // Once they finish, there is room again.
    await world.handle(1, enter);
    expect(a.of("error").at(-1)!.code).toBe("ENTER_TOO_FAST");
  });
});
