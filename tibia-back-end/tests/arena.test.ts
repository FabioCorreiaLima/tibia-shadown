import { afterEach, describe, expect, it } from "vitest";
import { DUEL_RULES, type DuelStats } from "../src/modules/duels/duel.service.js";
import { ARENA_RULES, arenaSpells } from "../src/realtime/arena-rules.js";
import { ArenaMatch } from "../src/realtime/arena-match.js";
import { insideWall } from "../src/realtime/town-map.js";
import { buildTestApp } from "./helpers.js";

const stats = (over: Partial<DuelStats> = {}): DuelStats => ({
  playerId: 1, name: "A", level: 10, vocation: "sorcerer", health: 240, attack: 40, defense: 20, element: "physical", protects: {}, ...over,
});
/** Always the middle of the spread and never a critical hit. */
const steady = (max: number) => (max === 100 ? 99 : 15);
const START = ARENA_RULES.countdownMs;

function match(a: Partial<DuelStats> = {}, b: Partial<DuelStats> = {}) {
  return new ArenaMatch(stats(a), stats({ playerId: 2, name: "B", ...b }), 0, steady);
}

/** Walks a character in small steps, as the game does; returns the time it got there. */
function walk(m: ArenaMatch, side: 1 | 2, x: number, y: number, from: number) {
  let now = from;
  for (;;) {
    const me = m.states(now)[side - 1]!;
    const gap = Math.hypot(x - me.x, y - me.y);
    if (gap < 0.5) return now;
    now += 100;
    const step = Math.min(gap, ARENA_RULES.walkSpeed / 10);
    expect(m.move(side, me.x + ((x - me.x) / gap) * step, me.y + ((y - me.y) / gap) * step, "right", "walk", now)).toBe(true);
  }
}

/** What a hit of power 1 takes between two of these: the attack less what the defense blocks of a sorcerer's. */
const FULL_HIT = 40 - 20 * DUEL_RULES.blocked.sorcerer!;

describe("arena map and spells", () => {
  it("softens a spell by its own element and the basic attack by the weapon's", () => {
    const lost = (spell: string, protects: Record<string, number>) => {
      const m = match({ element: "ice", attack: 200 }, { health: 1_000, defense: 0, protects });
      m.cast(1, spell, START);
      m.update(START + 1_700);
      return 2_500 - m.states(START + 1_700)[1].hp;
    };
    expect(lost("exori flam", { ice: 0.4 })).toBe(240);
    expect(lost("exori flam", { fire: 0.4 })).toBe(216);
    expect(lost("attack", { fire: 0.4 })).toBe(120);
    expect(lost("attack", { ice: 0.4 })).toBe(108);
  });

  it("starts both on free ground and gives every vocation an attack and four spells", () => {
    for (const [x, y] of ARENA_RULES.spawns) expect(insideWall(x, y, ARENA_RULES.ground.walls)).toBe(false);
    for (const vocation of ["Knight", "Paladin", "Sorcerer", "Druid"]) {
      const spells = arenaSpells(vocation);
      expect(spells).toHaveLength(5);
      expect(spells[0]!.key).toBe("attack");
    }
  });
});

describe("arena fight", () => {
  it("lets nobody move or cast before it starts", () => {
    const m = match();
    expect(m.move(1, 208, 455, "up", "walk", START - 1)).toBe(false);
    expect(m.cast(1, "attack", START - 1)).toBe(false);
    expect(m.cast(1, "attack", START)).toBe(true);
  });

  it("refuses running, and walking through a pillar", () => {
    const m = match();
    expect(m.move(1, 208, 348, "up", "walk", START + 100)).toBe(false);
    const now = walk(m, 1, 160, 456, START);
    const beside = walk(m, 1, 160, 368, now);
    expect(m.move(1, 130, 368, "right", "walk", beside + 1000)).toBe(false);
    expect(m.states(0)[0]).toMatchObject({ x: 160, y: 368 });
  });

  it("hits with a flying spell who stays still, by attack and defense", () => {
    const m = match();
    const now = walk(m, 1, 208, 348, START);
    m.takeEvents();
    m.cast(1, "exori flam", now);
    m.update(now + 400);
    expect(m.takeEvents().map((e) => e.t)).toEqual(["arena_cast"]);
    m.update(now + 1000);
    expect(m.takeEvents()).toEqual([{ t: "arena_hit", on: 2, spell: "exori flam", amount: Math.round(1.2 * FULL_HIT), crit: false, left: 600 - 38 }]);
  });

  it("misses who steps aside, and stops at a pillar", () => {
    const m = match();
    const now = walk(m, 1, 208, 348, START);
    m.cast(1, "attack", now);
    const aside = walk(m, 2, 248, 120, now);
    m.update(aside + 2000);
    expect(m.takeEvents().some((e) => e.t === "arena_hit")).toBe(false);

    const walled = match();
    let at = walk(walled, 1, 128, 456, START);
    at = walk(walled, 1, 128, 410, at);
    at = walk(walled, 2, 208, 300, at);
    at = walk(walled, 2, 128, 300, at);
    walled.cast(1, "attack", at);
    walled.update(at + 2000);
    expect(walled.takeEvents().some((e) => e.t === "arena_hit")).toBe(false);
  });

  it("keeps the cooldown of each spell and refuses spells of another vocation", () => {
    const m = match();
    expect(m.cast(1, "attack", START)).toBe(true);
    expect(m.cast(1, "attack", START + 799)).toBe(false);
    expect(m.cast(1, "attack", START + 800)).toBe(true);
    expect(m.cast(1, "exori hur", START + 900)).toBe(false);
  });

  it("explodes a mark after a while, only on who stayed", () => {
    const m = match();
    const now = walk(m, 1, 208, 348, START);
    m.cast(1, "exevo gran mas flam", now);
    m.update(now + 800);
    expect(m.states(now)[1].hp).toBe(600);
    m.update(now + 900);
    expect(m.states(now)[1].hp).toBe(600 - Math.round(1.8 * FULL_HIT));
    const again = now + 9000;
    m.cast(1, "exevo gran mas flam", again);
    walk(m, 2, 318, 120, again);
    m.update(again + 2000);
    expect(m.states(again)[1].hp).toBe(600 - Math.round(1.8 * FULL_HIT));
  });

  it("halves the damage under a guard and heals no more than was lost", () => {
    const m = match({}, { vocation: "knight" });
    const now = walk(m, 1, 208, 348, START);
    m.cast(2, "exura ico", now);
    expect(m.states(now)[1].hp).toBe(600);
    m.cast(2, "utamo tempo", now);
    expect(m.states(now)[1].guard).toBe(true);
    m.cast(1, "exori flam", now);
    m.update(now + 1000);
    expect(m.states(now)[1].hp).toBe(600 - Math.round(1.2 * FULL_HIT / 2));
    expect(m.states(now + 4001)[1].guard).toBe(false);
  });

  it("ends at zero health", () => {
    const m = match({ attack: 5000 });
    const now = walk(m, 1, 208, 348, START);
    m.cast(1, "attack", now);
    m.update(now + 1000);
    expect(m.result).toMatchObject({ winner: 1, reason: "ko", healthLeft: [600, 0] });
    expect(m.cast(2, "attack", now + 1100)).toBe(false);
  });

  it("ends on time for who has more health, or in a draw", () => {
    const draw = match();
    draw.update(draw.endsAt);
    expect(draw.result).toMatchObject({ winner: null, reason: "time", seconds: 120 });
    const m = match();
    const now = walk(m, 2, 208, 228, START);
    m.cast(2, "attack", now);
    m.update(m.endsAt);
    expect(m.result).toMatchObject({ winner: 2, reason: "time" });
  });

  it("gives the fight to the other side when one leaves", () => {
    const m = match();
    m.forfeit(1, START + 1000);
    expect(m.result).toMatchObject({ winner: 2, reason: "left" });
  });
});

describe("arena in the online world", () => {
  let built: Awaited<ReturnType<typeof buildTestApp>>;
  let now = 0;
  afterEach(async () => built?.app.close());

  async function world() {
    // Outside every timed event, so no invasion starts in the middle.
    now = Date.UTC(2026, 11, 18, 18, 0);
    built = await buildTestApp({ startLevel: 10, clock: () => now, duelRoll: steady });
  }

  async function join(name: string, vocationId = 1) {
    const { app, players } = built;
    const reg = await app.inject({ method: "POST", url: "/auth/register", payload: { email: `${name.toLowerCase()}@example.com`, password: "senha123", name } });
    const created = await app.inject({
      method: "POST", url: "/players", headers: { authorization: `Bearer ${reg.json().token}` }, payload: { name, vocationId },
    });
    const id = created.json().id as number;
    const inbox: any[] = [];
    const conn = {
      send: (m: unknown) => void inbox.push(m), close: () => {},
      sendText: (text: string) => { inbox.push(JSON.parse(text)); return true; },
    };
    app.gameWorld.join(await players.load(id), conn);
    return {
      id, inbox, conn,
      say: (m: any) => app.gameWorld.handle(id, m),
      last: (t: string) => inbox.filter((m) => m.t === t).at(-1),
    };
  }

  const settle = () => new Promise((r) => setTimeout(r, 20));
  async function tick(ms = 100) {
    now += ms;
    built.app.gameWorld.tick();
    await settle();
  }

  async function duel() {
    const [a, b] = [await join("Ana"), await join("Bia")];
    await a.say({ t: "duel_invite", to: b.id, arena: true });
    expect(b.last("duel_invited")).toMatchObject({ from: a.id, arena: true });
    await b.say({ t: "duel_answer", from: a.id, accept: true });
    expect(a.last("arena_start")).toMatchObject({ you: 1, walkSpeed: 100 });
    expect(b.last("arena_start")).toMatchObject({ you: 2 });
    expect(b.last("arena_start").fighters[0].spells).toHaveLength(5);
    return [a, b] as const;
  }

  it("takes both to the arena, saves who won, pays and brings them back", async () => {
    await world();
    const [a, b] = await duel();
    await a.say({ t: "enter_stage", stageId: "dark_forest", danger: 0 });
    expect(a.last("error")).toMatchObject({ code: "DUEL_NOT_FREE" });
    await tick(START);
    await a.say({ t: "move", x: 208, y: 446, dir: "up", anim: "walk" });
    await tick();
    expect(b.last("arena_state").fighters[0]).toMatchObject({ y: 446, anim: "walk" });
    await a.say({ t: "move", x: 208, y: 200, dir: "up", anim: "walk" });
    expect(a.last("correction")).toMatchObject({ x: 208, y: 446 });
    await b.say({ t: "arena_leave" });
    await settle();
    expect(a.last("arena_end")).toMatchObject({ winner: 1, reason: "left", counted: true, duel: { winnerId: a.id, goldGained: 20 } });
    expect(b.last("arena_end")).toMatchObject({ winner: 1 });
    expect(a.last("stage_left")).toMatchObject({ room: "town" });
    expect(built.duelRepo.duels).toHaveLength(1);
    expect(built.duelRepo.duels[0]).toMatchObject({ winner: 1, detail: { arena: { reason: "left" } } });
    expect(built.app.gameWorld.stats().rooms).toEqual({ town: 2 });
  });

  it("gives the fight to who stayed when the other loses the connection", async () => {
    await world();
    const [a, b] = await duel();
    await tick(START);
    built.app.gameWorld.leave(b.id, b.conn);
    await settle();
    expect(a.last("arena_end")).toMatchObject({ winner: 1, counted: true });
  });

  it("doesn't count a fight that never started or where nobody hit", async () => {
    await world();
    const [a, b] = await duel();
    await b.say({ t: "arena_leave" });
    await settle();
    expect(a.last("arena_end")).toMatchObject({ counted: false, duel: null });
    await a.say({ t: "duel_invite", to: b.id, arena: true });
    await b.say({ t: "duel_answer", from: a.id, accept: true });
    await tick(START);
    await tick(ARENA_RULES.fightMs);
    expect(a.last("arena_end")).toMatchObject({ winner: null, reason: "time", counted: false });
    expect(built.duelRepo.duels).toHaveLength(0);
  });

  it("finds an opponent in the same level range and forgets who stops looking", async () => {
    await world();
    const [a, b, c] = [await join("Ana"), await join("Bia"), await join("Caio")];
    await a.say({ t: "arena_look", on: true });
    expect(a.last("arena_waiting")).toMatchObject({ waiting: true });
    await c.say({ t: "arena_look", on: true });
    await c.say({ t: "arena_look", on: false });
    await tick();
    expect(a.last("arena_start")).toBeUndefined();
    await b.say({ t: "arena_look", on: true });
    await tick();
    expect(a.last("arena_start").fighters.map((f: any) => f.name)).toEqual(["Ana", "Bia"]);
    expect(c.last("arena_start")).toBeUndefined();
  });

  it("doesn't leave in the queue who gives up before the server answers", async () => {
    await world();
    const [a, b] = [await join("Ana"), await join("Bia")];
    await Promise.all([a.say({ t: "arena_look", on: true }), a.say({ t: "arena_look", on: false })]);
    await b.say({ t: "arena_look", on: true });
    await tick();
    expect(a.last("arena_waiting")).toMatchObject({ waiting: false });
    expect(b.last("arena_start")).toBeUndefined();
  });

  it("stops pairing two who fought each other enough today", async () => {
    await world();
    const [a, b] = await duel();
    for (let i = 0; i < 3; i++) {
      if (i > 0) {
        await a.say({ t: "duel_invite", to: b.id, arena: true });
        await b.say({ t: "duel_answer", from: a.id, accept: true });
      }
      await tick(START);
      await b.say({ t: "arena_leave" });
      await tick(20_000);
    }
    expect(built.duelRepo.duels).toHaveLength(3);
    const fights = a.inbox.filter((m) => m.t === "arena_start").length;
    await a.say({ t: "arena_look", on: true });
    await b.say({ t: "arena_look", on: true });
    await tick();
    expect(a.inbox.filter((m) => m.t === "arena_start")).toHaveLength(fights);
    const c = await join("Caio");
    await c.say({ t: "arena_look", on: true });
    await tick();
    expect(c.last("arena_start")).toBeDefined();
  });
});
