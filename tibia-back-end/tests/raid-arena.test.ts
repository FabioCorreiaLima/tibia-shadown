import { describe, expect, it } from "vitest";
import { AppError } from "../src/shared/errors.js";
import { silentLog } from "../src/shared/log.js";
import type { Player } from "../src/modules/players/player.types.js";
import type { StageService } from "../src/modules/stages/stage.service.js";
import type { StaminaView } from "../src/modules/stamina/stamina.service.js";
import { GameWorld } from "../src/realtime/game-world.js";
import type { ServerMessage } from "../src/realtime/protocol.js";
import { RAID_ARENA_RULES, RaidArena } from "../src/realtime/raid-arena.js";
import { insideWall } from "../src/realtime/town-map.js";

// Inside the night invasion (21:30 in Brasília).
const DURING = Date.UTC(2026, 11, 19, 0, 30);
const { ground, entry, bossStart, bossReach } = RAID_ARENA_RULES;

describe("the boss of the invasion", () => {
  it("stands and starts on free ground", () => {
    for (const [x, y] of [entry, bossStart]) expect(insideWall(x, y, ground.walls)).toBe(false);
  });

  it("walks to whoever is closest and stops within reach, never inside a pillar", () => {
    const arena = new RaidArena();
    arena.open(1, "ossuary_king");
    arena.welcome(7, 10);
    const target = { x: 160, y: 500 };
    let now = 1_000;
    arena.walk(now, [target]);
    for (let i = 0; i < 400; i++) {
      arena.walk((now += 100), [target, { x: 600, y: 80 }]);
      const { x, y } = arena.view()!;
      expect(insideWall(x, y, ground.walls)).toBe(false);
    }
    const { x, y } = arena.view()!;
    expect(Math.hypot(x - target.x, y - target.y)).toBeCloseTo(bossReach, 0);
  });
});

function world(fee?: { take: () => Promise<StaminaView>; giveBack: () => Promise<StaminaView> }) {
  let now = DURING;
  const w = new GameWorld({
    stages: {} as StageService, now: () => now, log: silentLog, raidFee: fee,
    raidPay: async () => ({ goldBalance: 1, gemsBalance: 1 }),
  });
  const join = (id: number) => {
    const got: ServerMessage[] = [];
    w.join({ id, accountId: id, name: `P${id}`, vocationName: "Knight", outfitName: "", level: 50 } as Player, {
      send: (m) => void got.push(m),
      sendText: (text) => { got.push(JSON.parse(text)); return true; },
      close: () => undefined,
    });
    return {
      id, got,
      say: (m: Parameters<GameWorld["handle"]>[1]) => w.handle(id, m),
      last: <T extends ServerMessage["t"]>(t: T) => got.findLast((m) => m.t === t) as Extract<ServerMessage, { t: T }> | undefined,
    };
  };
  const pass = (ms: number) => { now += ms; w.tick(); };
  /** Hits this until `done`, as fast as the server takes. */
  const beat = async (p: ReturnType<typeof join>, target: () => number | undefined, done: () => boolean) => {
    for (let i = 0; i < 2000 && !done(); i++) {
      pass(400);
      const id = target();
      if (id !== undefined) await p.say({ t: "raid_hit", id });
    }
    expect(done()).toBe(true);
  };
  const clearSquare = async (p: ReturnType<typeof join>) => {
    pass(0);
    await beat(p, () => p.last("raid_state")?.invaders[0]?.id, () => Boolean(p.last("raid_state")?.portal));
  };
  return { w, join, pass, beat, clearSquare };
}

const STAMINA = { current: 20, max: 30, secondsPerPoint: 600, nextIn: 600, costs: { stage: 5, training: 10, raidBoss: 10 }, potion: { points: 10, available: true } };

describe("the arena of the invasion's boss", () => {
  it("takes the fee once, shares the boss and brings everyone home when it falls", async () => {
    let taken = 0;
    const { join, pass, beat, clearSquare } = world({
      take: async () => { taken++; return STAMINA; }, giveBack: async () => STAMINA,
    });
    const [a, b] = [join(1), join(2)];
    await a.say({ t: "raid_arena_enter" });
    expect(a.last("error")?.code).toBe("RAID_PORTAL_CLOSED");
    await clearSquare(a);

    await a.say({ t: "raid_arena_enter" });
    const entered = a.last("raid_arena_entered")!;
    expect(entered).toMatchObject({ you: { x: entry[0], y: entry[1] }, stamina: STAMINA });
    expect(b.last("left")?.id).toBe(1);
    const alone = entered.max;
    await b.say({ t: "raid_arena_enter" });
    expect(a.last("joined")?.player.id).toBe(2);
    pass(100);
    expect(a.last("raid_boss")?.max).toBe(2 * alone);

    // Each one sees the blows of the others, once.
    await a.say({ t: "raid_hit", id: entered.id });
    pass(100);
    expect(b.last("raid_blows")?.blows).toEqual([[1, entered.id]]);
    const seen = b.got.length;
    pass(100);
    expect(b.got.slice(seen).some((m) => m.t === "raid_blows")).toBe(false);

    // Falling sends to town; the way back costs nothing and adds no life.
    await b.say({ t: "raid_arena_leave" });
    expect(b.last("stage_left")?.room).toBe("town");
    expect(b.last("raid_state")?.portal?.boss).toBe(entered.boss);
    await b.say({ t: "raid_arena_enter" });
    expect(b.last("raid_arena_entered")).toMatchObject({ stamina: null, max: 2 * alone });
    expect(taken).toBe(2);
    // Nobody leaves the arena for a stage.
    await b.say({ t: "enter_stage", stageId: "dark_forest", danger: 0 });
    expect(b.last("error")?.code).toBe("IN_STAGE");

    await beat(a, () => entered.id, () => a.last("raid_end") !== undefined);
    expect([a.last("raid_end")?.won, b.last("raid_end")?.won]).toEqual([true, true]);
    expect(b.last("stage_left")?.room).toBe("town");
    await new Promise((r) => setImmediate(r));
    expect(a.last("raid_reward")).toMatchObject({ gold: 150, gems: 3 });
    expect(b.last("raid_reward")).toBeUndefined();
  });

  it("stays shut for who has no stamina, and gives it back when the portal closes on the way in", async () => {
    let answer: () => Promise<StaminaView> = async () => { throw new AppError("Not enough stamina", 422, "NOT_ENOUGH_STAMINA"); };
    let back = 0;
    const { join, pass, clearSquare } = world({ take: () => answer(), giveBack: async () => { back++; return STAMINA; } });
    const a = join(1);
    await clearSquare(a);
    await a.say({ t: "raid_arena_enter" });
    expect(a.last("error")?.code).toBe("NOT_ENOUGH_STAMINA");
    answer = async () => { pass(3_600_000); return STAMINA; };
    await a.say({ t: "raid_arena_enter" });
    expect(a.last("error")?.code).toBe("RAID_PORTAL_CLOSED");
    expect(back).toBe(1);
    expect(a.last("raid_arena_entered")).toBeUndefined();
  });

  it("pays many helpers a few at a time, and one failure doesn't stop the rest", async () => {
    let now = DURING;
    let [running, most] = [0, 0];
    const paid: number[] = [];
    const w = new GameWorld({
      stages: {} as StageService, now: () => now, log: silentLog,
      raidPay: async (id) => {
        most = Math.max(most, ++running);
        await new Promise((r) => setImmediate(r));
        running--;
        if (id === 3) throw new Error("no answer");
        paid.push(id);
        return null;
      },
    });
    const conn = { send: () => undefined, sendText: () => true, close: () => undefined };
    const ids = Array.from({ length: 12 }, (_, i) => i + 1);
    for (const id of ids) w.join({ id, accountId: id, name: `P${id}`, level: 1 } as Player, conn);
    w.tick();
    for (const id of ids) await w.handle(id, { t: "raid_hit", id: 1 });
    now += 3_600_000;
    w.tick();
    await w.stop();
    expect(most).toBe(4);
    expect(paid.sort((a, b) => a - b)).toEqual(ids.filter((id) => id !== 3));
  });
});
