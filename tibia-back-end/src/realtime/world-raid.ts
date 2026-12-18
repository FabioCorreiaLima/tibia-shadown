import { activeEvents, TIMED_EVENTS, type TimedEvent } from "../modules/events/timed-events.js";
import { insideWall } from "./town-map.js";

/**
 * The world invasion: during an "invasao" timed event, monsters appear around
 * the town square for everyone online. The server owns them: their places,
 * their life and every hit. Whoever helped gets gold (and gems on a win) when
 * the invasion ends, more for more damage.
 */
export const RAID_RULES = {
  /** Timed events whose key starts with this start an invasion. */
  eventPrefix: "invasao",
  /** The middle of the ring the invaders stand on (north of the spawn). */
  center: [784, 800] as const,
  rings: [150, 230] as const,
  baseInvaders: 6,
  perPlayer: 2,
  maxInvaders: 20,
  invaderHealth: 400,
  /** How close, in pixels, a character must stand to hit an invader. */
  hitRange: 120,
  hitsPerSecond: 3,
  damageBase: 10,
  damagePerLevel: 2,
  winGold: 150,
  loseGold: 60,
  winGems: 3,
} as const;

export type RaidRules = typeof RAID_RULES;

export interface Invader { id: number; x: number; y: number; hp: number; max: number }

export interface RaidView { active: boolean; endsAt: number | null; invaders: Invader[] }

export interface RaidPayout { playerId: number; gold: number; gems: number; damage: number }

export interface RaidEnd { won: boolean; ref: string; payouts: RaidPayout[] }

/** Free spots on two rings around the square, away from walls and the edges. */
export function invaderSpots(rules: RaidRules = RAID_RULES): [number, number][] {
  const spots: [number, number][] = [];
  const [cx, cy] = rules.center;
  for (const radius of rules.rings) {
    const count = Math.round((2 * Math.PI * radius) / 70);
    for (let i = 0; i < count; i++) {
      const a = (2 * Math.PI * i) / count + (radius === rules.rings[0] ? 0 : Math.PI / count);
      const x = Math.round(cx + Math.cos(a) * radius);
      const y = Math.round(cy + Math.sin(a) * radius);
      if (x < 80 || y < 80 || x > 1456 || y > 1200) continue;
      if (insideWall(x, y) || insideWall(x - 12, y) || insideWall(x + 12, y) || insideWall(x, y - 16) || insideWall(x, y + 8)) continue;
      spots.push([x, y]);
    }
  }
  return spots;
}

export class WorldRaid {
  private readonly invaders = new Map<number, Invader>();
  private readonly damage = new Map<number, number>();
  private readonly spots: [number, number][];
  private ranWindow: string | null = null;
  private endsAt: number | null = null;
  private nextId = 1;
  /** True when the invaders changed and the town should hear about it. */
  dirty = false;

  constructor(
    private readonly events: readonly TimedEvent[] = TIMED_EVENTS,
    readonly rules: RaidRules = RAID_RULES,
  ) {
    this.spots = invaderSpots(rules);
  }

  get active() {
    return this.endsAt !== null;
  }

  view(): RaidView {
    return { active: this.active, endsAt: this.endsAt, invaders: [...this.invaders.values()].map((i) => ({ ...i })) };
  }

  /**
   * Called on every tick. Starts the invasion once per event window and ends
   * it when the window closes with invaders still standing.
   */
  update(now: number, playersInTown: number): { started?: true; ended?: RaidEnd } {
    if (this.active) {
      if (now >= this.endsAt!) return { ended: this.finish(false) };
      return {};
    }
    const window = activeEvents(now, this.events).find((e) => e.key.startsWith(this.rules.eventPrefix));
    if (!window) return {};
    const key = `${window.key}:${window.startsAt.toISOString()}`;
    if (this.ranWindow === key) return {};
    this.ranWindow = key;
    this.endsAt = window.endsAt.getTime();
    this.damage.clear();
    this.invaders.clear();
    const count = Math.min(this.rules.maxInvaders, this.spots.length,
      this.rules.baseInvaders + this.rules.perPlayer * Math.max(0, playersInTown));
    // Spread the invaders around the whole ring rather than bunching them.
    const step = this.spots.length / Math.max(1, count);
    for (let i = 0; i < count; i++) {
      const [x, y] = this.spots[Math.floor(i * step)]!;
      const id = this.nextId++;
      this.invaders.set(id, { id, x, y, hp: this.rules.invaderHealth, max: this.rules.invaderHealth });
    }
    this.dirty = true;
    return { started: true };
  }

  /**
   * A hit from a character standing at x, y. Returns the damage dealt, or 0
   * when the hit doesn't count (no invasion, unknown invader, too far away),
   * and the end of the invasion when this hit felled the last invader.
   */
  hit(playerId: number, level: number, invaderId: number, x: number, y: number): { dealt: number; ended?: RaidEnd } {
    if (!this.active) return { dealt: 0 };
    const inv = this.invaders.get(invaderId);
    if (!inv || inv.hp <= 0) return { dealt: 0 };
    if (Math.hypot(inv.x - x, inv.y - y) > this.rules.hitRange) return { dealt: 0 };
    const dealt = Math.min(inv.hp, this.rules.damageBase + this.rules.damagePerLevel * Math.max(1, level));
    inv.hp -= dealt;
    this.damage.set(playerId, (this.damage.get(playerId) ?? 0) + dealt);
    this.dirty = true;
    if (inv.hp <= 0) this.invaders.delete(invaderId);
    if (this.invaders.size === 0) return { dealt, ended: this.finish(true) };
    return { dealt };
  }

  private finish(won: boolean): RaidEnd {
    const ref = `raid:${this.ranWindow}`;
    const helpers = [...this.damage.entries()].filter(([, d]) => d > 0);
    const totalHealth = Math.max(1, helpers.reduce((sum, [, d]) => sum + d, 0));
    // A fair share is the damage each helper would do if all did the same.
    const fairShare = totalHealth / Math.max(1, helpers.length);
    const base = won ? this.rules.winGold : this.rules.loseGold;
    const payouts = helpers.map(([playerId, damage]) => ({
      playerId,
      damage,
      gold: Math.round(base * (0.4 + 0.6 * Math.min(1, damage / fairShare))),
      gems: won ? this.rules.winGems : 0,
    }));
    this.invaders.clear();
    this.damage.clear();
    this.endsAt = null;
    this.dirty = true;
    return { won, ref, payouts };
  }
}
