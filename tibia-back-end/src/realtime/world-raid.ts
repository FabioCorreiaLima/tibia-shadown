import { activeEvents, TIMED_EVENTS, type TimedEvent } from "../modules/events/timed-events.js";
import { RaidArena } from "./raid-arena.js";
import { insideWall, TOWN_LAYOUT } from "./town-map.js";

/**
 * The world invasion: during an "invasao" timed event, monsters appear around
 * the town square for everyone online. The server owns them: their places,
 * their life and every hit. When the last one falls a portal opens to one of
 * the stage bosses (see raid-arena.ts), and only its defeat wins the invasion.
 * Whoever helped gets gold when it ends, more for more damage, and whoever hurt
 * the boss gets gems too on a win.
 */
export const RAID_RULES = {
  /** Timed events whose key starts with this start an invasion. */
  eventPrefix: "invasao",
  /** The middle of the ring the invaders stand on: just south of the fountain. */
  center: [608, 600] as const,
  rings: [150, 230] as const,
  baseInvaders: 6,
  perPlayer: 2,
  maxInvaders: 20,
  invaderHealth: 400,
  /** How close, in pixels, a character must stand to hit an invader: the reach of a bow or a wand, plus a little. */
  hitRange: 400,
  /** Where the way to the boss opens, clear of the fountain. */
  portal: [608, 628] as const,
  /** How close to the portal a character must stand to go in. */
  portalRange: 110,
  /** One of these waits behind the portal when the monsters fall; the game knows them by these ids. */
  bosses: ["abyssal_behemoth", "thorn_matriarch", "crowned_beholder", "glacial_colossus", "ossuary_king", "bell_gargoyle",
    "stained_glass_knight", "dune_scarab", "armored_crab", "magma_smith", "storm_griffin", "ore_golem"],
  hitsPerSecond: 3,
  damageBase: 10,
  damagePerLevel: 2,
  winGold: 150,
  loseGold: 60,
  winGems: 3,
} as const;

export type RaidRules = typeof RAID_RULES;

export interface Invader { id: number; x: number; y: number; hp: number; max: number }

/** `portal` is where it opened and the boss behind it; null while there are monsters in the square. */
export interface RaidView { active: boolean; endsAt: number | null; invaders: Invader[]; portal: { boss: string; x: number; y: number } | null }

export interface RaidPayout { playerId: number; gold: number; gems: number; damage: number }

/** `ended` comes with the hit that wins the invasion. */
export interface RaidHit { dealt: number; ended?: RaidEnd }

export interface RaidEnd { won: boolean; ref: string; payouts: RaidPayout[] }

/** Free spots on two rings around the square, away from walls and the edges. */
export function invaderSpots(rules: RaidRules = RAID_RULES): [number, number][] {
  const spots: [number, number][] = [];
  const [cx, cy] = rules.center;
  const [width, height] = TOWN_LAYOUT.size;
  for (const radius of rules.rings) {
    const count = Math.round((2 * Math.PI * radius) / 70);
    for (let i = 0; i < count; i++) {
      const a = (2 * Math.PI * i) / count + (radius === rules.rings[0] ? 0 : Math.PI / count);
      const x = Math.round(cx + Math.cos(a) * radius);
      const y = Math.round(cy + Math.sin(a) * radius);
      if (x < 80 || y < 80 || x > width - 80 || y > height - 80) continue;
      if (insideWall(x, y) || insideWall(x - 12, y) || insideWall(x + 12, y) || insideWall(x, y - 16) || insideWall(x, y + 8)) continue;
      spots.push([x, y]);
    }
  }
  return spots;
}

export class WorldRaid {
  private readonly invaders = new Map<number, Invader>();
  private readonly damage = new Map<number, number>();
  readonly arena = new RaidArena();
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
    const boss = this.arena.view()?.boss;
    const [x, y] = this.rules.portal;
    return {
      active: this.active, endsAt: this.endsAt, invaders: [...this.invaders.values()].map((i) => ({ ...i })),
      portal: boss ? { boss, x, y } : null,
    };
  }

  /**
   * Called on every tick. Starts the invasion once per event window and ends
   * it when the window closes with the boss still standing.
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
   * when the hit doesn't count (no invasion, unknown invader, too far away).
   * The last one to fall opens the portal.
   */
  hit(playerId: number, level: number, invaderId: number, x: number, y: number): RaidHit {
    if (!this.active) return { dealt: 0 };
    const inv = this.invaders.get(invaderId);
    if (!inv || inv.hp <= 0) return { dealt: 0 };
    if (Math.hypot(inv.x - x, inv.y - y) > this.rules.hitRange) return { dealt: 0 };
    const dealt = Math.min(inv.hp, this.power(level));
    inv.hp -= dealt;
    this.count(playerId, dealt);
    this.dirty = true;
    if (inv.hp <= 0) this.invaders.delete(invaderId);
    if (this.invaders.size === 0) this.openPortal();
    return { dealt };
  }

  /** A hit on the boss, from inside its arena; the one that fells it wins the invasion. */
  hitBoss(playerId: number, level: number, bossId: number, x: number, y: number): RaidHit {
    if (!this.active || this.arena.view()?.id !== bossId) return { dealt: 0 };
    const dealt = this.arena.hit(playerId, this.power(level), { x, y });
    this.count(playerId, dealt);
    return this.arena.isWon ? { dealt, ended: this.finish(true) } : { dealt };
  }

  /** Someone comes in to fight the boss. */
  welcome(playerId: number, level: number) {
    this.arena.welcome(playerId, this.power(level));
  }

  /** The damage of one hit. */
  private power(level: number) {
    return this.rules.damageBase + this.rules.damagePerLevel * Math.max(1, level);
  }

  private count(playerId: number, dealt: number) {
    this.damage.set(playerId, (this.damage.get(playerId) ?? 0) + dealt);
  }

  private openPortal() {
    // Another boss each time: the end of the window picks it.
    const turn = Math.floor(this.endsAt! / 3_600_000) % this.rules.bosses.length;
    this.arena.open(this.nextId++, this.rules.bosses[turn]!);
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
      gems: won && this.arena.hasHurtIt(playerId) ? this.rules.winGems : 0,
    }));
    this.invaders.clear();
    this.arena.close();
    this.damage.clear();
    this.endsAt = null;
    this.dirty = true;
    return { won, ref, payouts };
  }
}
