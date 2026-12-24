import { blockedBy, throughProtection, type DuelOutcome, type DuelStats, type DuelTotals } from "../modules/duels/duel.service.js";
import { ARENA_RULES, arenaSpells, type ArenaRules, type ArenaSpell } from "./arena-rules.js";
import { tryMove, type Mover } from "./movement.js";
import type { Anim, ArenaEvent, ArenaFighterState, Direction } from "./protocol.js";
import { pathBlocked } from "./town-map.js";

export type Side = 1 | 2;
export type ArenaEnd = "ko" | "time" | "left";

export interface ArenaResult extends DuelOutcome {
  reason: ArenaEnd;
  seconds: number;
}

interface Fighter extends Mover {
  stats: DuelStats;
  health: number;
  spells: readonly ArenaSpell[];
  /** When each spell can be cast again, by its key. */
  readyAt: Map<string, number>;
  guard: { until: number; share: number };
  totals: DuelTotals;
}

interface Bolt { by: Side; spell: string; power: number; x: number; y: number; dx: number; dy: number; left: number; speed: number }
interface Mark { by: Side; spell: string; power: number; x: number; y: number; radius: number; at: number }

/**
 * One fight in the arena. It knows the rules and nothing about sockets: it is
 * told who moved or cast and what time it is, and leaves what happened in
 * takeEvents().
 */
export class ArenaMatch {
  readonly startsAt: number;
  readonly endsAt: number;
  private readonly fighters: [Fighter, Fighter];
  private bolts: Bolt[] = [];
  private marks: Mark[] = [];
  private events: ArenaEvent[] = [];
  private updatedAt: number;
  private ended: ArenaResult | null = null;

  constructor(
    a: DuelStats,
    b: DuelStats,
    now: number,
    private readonly roll: (max: number) => number,
    readonly rules: ArenaRules = ARENA_RULES,
  ) {
    this.startsAt = now + rules.countdownMs;
    this.endsAt = this.startsAt + rules.fightMs;
    this.updatedAt = this.startsAt;
    this.fighters = [this.fighter(a, 0), this.fighter(b, 1)];
  }

  private fighter(duelStats: DuelStats, index: 0 | 1): Fighter {
    const stats = { ...duelStats, health: Math.round(duelStats.health * this.rules.healthFactor) };
    const [x, y] = this.rules.spawns[index];
    return {
      stats, x, y, dir: index === 0 ? "up" : "down", anim: "idle", lastMoveAt: this.startsAt, reach: this.rules.ground.moveSlack,
      health: stats.health, spells: arenaSpells(stats.vocation), readyAt: new Map(),
      guard: { until: 0, share: 0 }, totals: { damage: 0, crits: 0, hits: 0 },
    };
  }

  get result() {
    return this.ended;
  }

  /** What the character brought, with the health of the arena. */
  statsOf(side: Side) {
    return this.fighters[side - 1]!.stats;
  }

  spellsOf(side: Side) {
    return this.fighters[side - 1]!.spells;
  }

  states(now: number): [ArenaFighterState, ArenaFighterState] {
    const view = (f: Fighter): ArenaFighterState => ({
      x: f.x, y: f.y, dir: f.dir, anim: f.anim, hp: f.health, max: f.stats.health, guard: f.guard.until > now,
    });
    return [view(this.fighters[0]), view(this.fighters[1])];
  }

  /** What happened since the last call, in order. */
  takeEvents(): ArenaEvent[] {
    const events = this.events;
    this.events = [];
    return events;
  }

  private running(now: number) {
    return !this.ended && now >= this.startsAt && now < this.endsAt;
  }

  /** False when the step is refused and the game must go back to where the server has them. */
  move(side: Side, x: number, y: number, dir: Direction, anim: Anim, now: number): boolean {
    if (!this.running(now)) return false;
    return tryMove(this.fighters[side - 1]!, x, y, dir, anim, now, this.rules.ground);
  }

  /** Casts a spell aimed at the opponent. One still cooling down, or unknown, does nothing. */
  cast(side: Side, key: string, now: number): boolean {
    if (!this.running(now)) return false;
    this.update(now);
    const me = this.fighters[side - 1]!;
    const spell = me.spells.find((s) => s.key === key);
    if (this.ended || !spell || (me.readyAt.get(key) ?? 0) > now) return false;
    me.readyAt.set(key, now + spell.cooldown);
    const other = this.fighters[2 - side]!;
    const gap = Math.hypot(other.x - me.x, other.y - me.y);
    const aim = gap > 0.5 ? { x: (other.x - me.x) / gap, y: (other.y - me.y) / gap } : { x: 0, y: side === 1 ? -1 : 1 };
    // Where it is going: a mark never lands farther than its range.
    const reach = spell.kind === "mark" ? Math.min(gap, spell.range) : gap;
    const to = { x: Math.round(me.x + aim.x * reach), y: Math.round(me.y + aim.y * reach) };
    this.events.push({ t: "arena_cast", by: side, spell: key, kind: spell.kind, x: me.x, y: me.y, tx: to.x, ty: to.y });
    switch (spell.kind) {
      case "strike":
        if (gap <= spell.range && !this.walled(me, other)) this.hit(side, key, spell.power, now);
        break;
      case "burst":
        if (gap <= spell.radius) this.hit(side, key, spell.power, now);
        break;
      case "bolt":
        this.bolts.push({ by: side, spell: key, power: spell.power, x: me.x, y: me.y, dx: aim.x, dy: aim.y, left: spell.range, speed: spell.speed });
        break;
      case "mark":
        this.marks.push({ by: side, spell: key, power: spell.power, ...to, radius: spell.radius, at: now + spell.delay });
        break;
      case "heal": {
        const amount = Math.min(me.stats.health - me.health, Math.round(me.stats.health * spell.share));
        me.health += amount;
        this.events.push({ t: "arena_heal", on: side, amount, left: me.health });
        break;
      }
      case "guard":
        me.guard = { until: now + spell.duration, share: spell.share };
        break;
    }
    return true;
  }

  /** Flies the bolts, explodes the marks and ends the fight when the time is over. */
  update(now: number) {
    if (this.ended || now < this.startsAt) return;
    const until = Math.min(now, this.endsAt);
    this.fly(Math.max(0, until - this.updatedAt) / 1000, until);
    this.updatedAt = until;
    for (const m of this.marks.filter((m) => m.at <= until)) {
      if (this.ended) break;
      const target = this.fighters[2 - m.by]!;
      if (Math.hypot(target.x - m.x, target.y - m.y) <= m.radius) this.hit(m.by, m.spell, m.power, until);
    }
    this.marks = this.marks.filter((m) => m.at > until);
    if (!this.ended && now >= this.endsAt) this.finish(this.healthier(), "time", now);
  }

  /** The other one wins when a character leaves the fight. */
  forfeit(side: Side, now: number) {
    if (!this.ended) this.finish((3 - side) as Side, "left", now);
  }

  private fly(seconds: number, now: number) {
    this.bolts = this.bolts.filter((b) => {
      if (this.ended) return false;
      const step = Math.min(b.left, b.speed * seconds);
      const x = b.x + b.dx * step;
      const y = b.y + b.dy * step;
      const target = this.fighters[2 - b.by]!;
      // The closest the bolt passed to the opponent on this step.
      const along = Math.max(0, Math.min(step, (target.x - b.x) * b.dx + (target.y - b.y) * b.dy));
      const near = { x: b.x + b.dx * along, y: b.y + b.dy * along };
      if (Math.hypot(target.x - near.x, target.y - near.y) <= this.rules.boltRadius && !this.walled(b, near)) {
        this.hit(b.by, b.spell, b.power, now);
        return false;
      }
      if (this.walled(b, { x, y })) return false;
      b.x = x;
      b.y = y;
      b.left -= step;
      return b.left > 0;
    });
  }

  private walled(from: { x: number; y: number }, to: { x: number; y: number }) {
    return pathBlocked(from.x, from.y, to.x, to.y, this.rules.ground.walls);
  }

  /** The attack times the power of the spell and 0.85 to 1.15, less what the other side's defense blocks and the gear takes off its element. */
  private hit(by: Side, spell: string, power: number, now: number) {
    const me = this.fighters[by - 1]!;
    const other = this.fighters[2 - by]!;
    const spread = (85 + this.roll(31)) / 100;
    const crit = this.roll(100) < this.rules.critPercent;
    const element = me.spells.find((s) => s.key === spell)?.element ?? me.stats.element;
    let damage = power * (me.stats.attack * spread - blockedBy(me.stats, other.stats)) * throughProtection(other.stats, element);
    if (crit) damage *= this.rules.critMultiplier;
    if (other.guard.until > now) damage *= 1 - other.guard.share;
    const dealt = Math.min(other.health, Math.max(1, Math.round(damage)));
    other.health -= dealt;
    me.totals.damage += dealt;
    me.totals.hits++;
    if (crit) me.totals.crits++;
    this.events.push({ t: "arena_hit", on: (3 - by) as Side, spell, amount: dealt, crit, left: other.health });
    if (other.health <= 0) this.finish(by, "ko", now);
  }

  /** Who has more of their health left; null when it is the same share. */
  private healthier(): Side | null {
    const [a, b] = this.fighters;
    const diff = a.health * b.stats.health - b.health * a.stats.health;
    return diff > 0 ? 1 : diff < 0 ? 2 : null;
  }

  private finish(winner: Side | null, reason: ArenaEnd, now: number) {
    const [a, b] = this.fighters;
    this.bolts = [];
    this.marks = [];
    this.ended = {
      winner, reason, seconds: Math.max(0, Math.round((Math.min(now, this.endsAt) - this.startsAt) / 1000)),
      healthLeft: [a.health, b.health], totals: [a.totals, b.totals],
    };
  }
}
