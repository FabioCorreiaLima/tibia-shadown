import type { Ground } from "./movement.js";
import { pathBlocked } from "./town-map.js";

/** Where the boss of a world invasion is fought. The game receives the map on the way in, so it lives only here. */
const EDGE = 16;
const SIDE = 640;
const pillar = (x: number, y: number) => [x, y, 32, 32] as const;

export const RAID_ARENA_RULES = {
  ground: {
    width: SIDE, height: SIDE,
    walls: [
      [0, 0, SIDE, EDGE * 4], [0, SIDE - EDGE, SIDE, EDGE], [0, 0, EDGE, SIDE], [SIDE - EDGE, 0, EDGE, SIDE],
      pillar(144, 192), pillar(464, 192), pillar(144, 432), pillar(464, 432),
    ],
    /** The same as in town, dash included. */
    maxSpeed: 320,
    moveSlack: 48,
  } satisfies Ground as Ground,
  entry: [320, 560] as const,
  bossStart: [320, 260] as const,
  /** The boss walks slower than anyone and stops this close, in pixels. */
  bossSpeed: 38,
  bossReach: 64,
  /** The boss's life grows by this many hits of each one who comes in. */
  hitsPerFighter: 200,
  /** How close a character must stand to hit it: the reach of a bow or a wand, plus a little. */
  hitRange: 400,
} as const;

export type RaidArenaRules = typeof RAID_ARENA_RULES;

export interface RaidBoss { id: number; boss: string; x: number; y: number; hp: number; max: number }

interface Place { x: number; y: number }

/** The boss of an invasion and who came to fight it. Knows nothing about rooms or messages. */
export class RaidArena {
  private boss: RaidBoss | null = null;
  private readonly fighters = new Set<number>();
  private readonly hurtIt = new Set<number>();
  private walkedAt = 0;
  /** True when the boss changed and the arena should hear about it. */
  dirty = false;

  constructor(readonly rules: RaidArenaRules = RAID_ARENA_RULES) {}

  get isOpen() {
    return this.boss !== null;
  }

  view(): RaidBoss | null {
    return this.boss && { ...this.boss };
  }

  open(id: number, boss: string) {
    const [x, y] = this.rules.bossStart;
    this.boss = { id, boss, x, y, hp: 0, max: 0 };
    this.fighters.clear();
    this.hurtIt.clear();
  }

  close() {
    this.boss = null;
  }

  /** Whether this character already came in against this boss: the way back is free. */
  knows(playerId: number) {
    return this.fighters.has(playerId);
  }

  /** Counts someone in; the first time, the boss gets life for one more. */
  welcome(playerId: number, power: number) {
    if (!this.boss || this.fighters.has(playerId)) return;
    this.fighters.add(playerId);
    const life = power * this.rules.hitsPerFighter;
    this.boss.hp += life;
    this.boss.max += life;
    this.dirty = true;
  }

  /** Damage dealt by a hit from someone standing at x, y; 0 when it doesn't count. */
  hit(playerId: number, power: number, { x, y }: Place): number {
    const boss = this.boss;
    if (!boss || Math.hypot(boss.x - x, boss.y - y) > this.rules.hitRange) return 0;
    const dealt = Math.min(boss.hp, power);
    boss.hp -= dealt;
    if (dealt > 0) this.hurtIt.add(playerId);
    this.dirty = true;
    return dealt;
  }

  /** True when the boss has fought and has no life left. */
  get isWon() {
    return this.boss !== null && this.boss.max > 0 && this.boss.hp <= 0;
  }

  hasHurtIt(playerId: number) {
    return this.hurtIt.has(playerId);
  }

  /** Walks the boss towards whoever is closest. */
  walk(now: number, fighters: readonly Place[]) {
    const seconds = Math.min(1, Math.max(0, now - this.walkedAt) / 1000);
    this.walkedAt = now;
    const boss = this.boss;
    if (!boss || fighters.length === 0) return;
    const far = (p: Place) => Math.hypot(p.x - boss.x, p.y - boss.y);
    const prey = fighters.reduce((a, b) => (far(b) < far(a) ? b : a));
    const distance = far(prey);
    const step = Math.min(this.rules.bossSpeed * seconds, distance - this.rules.bossReach);
    if (step <= 0) return;
    // A pillar stops only the direction it is in, so the boss slides along it.
    this.stepTo(boss.x + ((prey.x - boss.x) / distance) * step, boss.y);
    this.stepTo(boss.x, boss.y + ((prey.y - boss.y) / distance) * step);
  }

  private stepTo(x: number, y: number) {
    const boss = this.boss!;
    if (pathBlocked(boss.x, boss.y, x, y, this.rules.ground.walls)) return;
    boss.x = x;
    boss.y = y;
    this.dirty = true;
  }
}
