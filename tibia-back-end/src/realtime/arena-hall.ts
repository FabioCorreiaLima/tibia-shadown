import type { DuelStats } from "../modules/duels/duel.service.js";
import { assertUnlocked } from "../modules/players/unlock-rules.js";
import { AppError } from "../shared/errors.js";
import type { Log } from "../shared/log.js";
import { ArenaMatch, type ArenaResult, type Side } from "./arena-match.js";
import type { Anim, Direction, ServerMessage } from "./protocol.js";
import type { Session } from "./session.js";

/** What the arena needs from the ranked duels: who may fight, with what, and saving the result. */
export interface ArenaDuels {
  /** Throws when this character can't fight more ranked duels today. */
  checkDailyLimit(playerId: number): Promise<void>;
  /** The numbers of both; throws when these two can't fight each other now. */
  prepare(aId: number, bId: number): Promise<[DuelStats, DuelStats]>;
  settleArena(a: DuelStats, b: DuelStats, result: ArenaResult): Promise<{ winnerId: number | null } & Record<string, unknown>>;
  roll(max: number): number;
}

interface HallDeps {
  /** Null while duels are closed. */
  duels: ArenaDuels | null;
  isHere: (s: Session) => boolean;
  /** Can start a fight now: in town, not leaving, not already in one. */
  free: (s: Session | undefined) => s is Session;
  /** Takes the character out of town, into the room of the fight. */
  enter: (s: Session, room: string) => void;
  backToTown: (s: Session) => void;
  /** Tells everyone in town. */
  announce: (text: string) => void;
  bracketOf: (level: number) => string;
  now: () => number;
  log: Log;
}

interface Bout { match: ArenaMatch; sides: [Session, Session]; closed: boolean }

/** Characters looking for an opponent, and the fights going on in the arena. */
export class ArenaHall {
  private waiting: Session[] = [];
  private readonly bouts = new Map<number, { bout: Bout; side: Side }>();
  /** Pairs that can't fight again today; the queue skips them until one leaves it. */
  private readonly refused = new Set<string>();
  private pairing = false;
  private nextRoom = 1;

  constructor(private readonly deps: HallDeps) {}

  has(playerId: number) {
    return this.bouts.has(playerId);
  }

  // --- Looking for an opponent ---------------------------------------------

  async look(s: Session) {
    if (!this.deps.duels) throw new AppError("Duels are not open", 503, "DUELS_CLOSED");
    if (!this.deps.free(s)) throw new AppError("You can only duel in town", 409, "DUEL_NOT_FREE");
    assertUnlocked(s, "duel");
    if (!this.waiting.includes(s)) {
      await this.deps.duels.checkDailyLimit(s.id);
      if (!this.deps.isHere(s) || !this.deps.free(s) || this.waiting.includes(s)) return;
      this.waiting.push(s);
    }
    s.conn.send({ t: "arena_waiting", waiting: true });
  }

  stopLooking(s: Session) {
    if (!this.waiting.includes(s)) return;
    this.waiting = this.waiting.filter((o) => o !== s);
    for (const pair of this.refused) if (pair.split("-").includes(String(s.id))) this.refused.delete(pair);
    s.conn.send({ t: "arena_waiting", waiting: false });
  }

  /** Puts together the first two of the same level range who may fight. */
  async pair() {
    if (this.pairing || this.waiting.length < 2) return;
    this.pairing = true;
    try {
      for (const [a, b] of this.pairs()) {
        try {
          await this.begin(a, b);
        } catch (err) {
          if (!(err instanceof AppError)) throw err;
          this.refused.add(this.pairKey(a, b));
          if (err.code === "DUEL_DAILY_LIMIT") this.stopLooking(a);
          if (err.code === "DUEL_OPPONENT_LIMIT") this.stopLooking(b);
        }
      }
    } catch (err) {
      this.deps.log.error({ err }, "arena pairing failed");
    } finally {
      this.pairing = false;
    }
  }

  private pairs(): [Session, Session][] {
    const found: [Session, Session][] = [];
    const taken = new Set<Session>();
    for (const [i, a] of this.waiting.entries()) {
      if (taken.has(a) || !this.deps.free(a)) continue;
      const b = this.waiting.slice(i + 1).find((o) => !taken.has(o) && this.deps.free(o)
        && this.deps.bracketOf(o.level) === this.deps.bracketOf(a.level) && !this.refused.has(this.pairKey(a, o)));
      if (!b) continue;
      taken.add(a).add(b);
      found.push([a, b]);
    }
    return found;
  }

  private pairKey(a: Session, b: Session) {
    return [a.id, b.id].sort((x, y) => x - y).join("-");
  }

  // --- The fight -------------------------------------------------------------

  /** Takes both to the arena; throws when they can't fight each other now. */
  async begin(a: Session, b: Session) {
    if (!this.deps.duels) throw new AppError("Duels are not open", 503, "DUELS_CLOSED");
    a.dueling = true;
    b.dueling = true;
    try {
      const [statsA, statsB] = await this.deps.duels.prepare(a.id, b.id);
      const ready = (s: Session) => this.deps.isHere(s) && this.deps.free({ ...s, dueling: false });
      if (!ready(a) || !ready(b)) throw new AppError("The other character left", 409, "DUEL_EXPIRED");
      this.stopLooking(a);
      this.stopLooking(b);
      this.open(a, b, new ArenaMatch(statsA, statsB, this.deps.now(), (max) => this.deps.duels!.roll(max)));
    } catch (err) {
      a.dueling = false;
      b.dueling = false;
      throw err;
    }
  }

  private open(a: Session, b: Session, match: ArenaMatch) {
    const bout: Bout = { match, sides: [a, b], closed: false };
    const room = `arena:${this.nextRoom++}`;
    const now = this.deps.now();
    const { ground, walkSpeed, fightMs, countdownMs } = match.rules;
    const states = match.states(now);
    const fighters = bout.sides.map((s, i) => ({
      id: s.id, name: s.name, level: s.level, vocation: s.vocation, outfit: s.outfit,
      spells: match.spellsOf((i + 1) as Side), ...states[i as 0 | 1],
    }));
    bout.sides.forEach((s, i) => {
      const side = (i + 1) as Side;
      this.bouts.set(s.id, { bout, side });
      this.deps.enter(s, room);
      s.conn.send({
        t: "arena_start", you: side, countdownMs, fightMs, walkSpeed, fighters,
        map: { width: ground.width, height: ground.height, walls: ground.walls },
      });
    });
  }

  move(s: Session, x: number, y: number, dir: Direction, anim: Anim) {
    const found = this.bouts.get(s.id);
    if (!found) return;
    const now = this.deps.now();
    if (!s.moves.hit(now) || found.bout.match.move(found.side, x, y, dir, anim, now)) return;
    const at = found.bout.match.states(now)[found.side - 1]!;
    s.conn.send({ t: "correction", x: at.x, y: at.y });
  }

  cast(s: Session, spell: string): Promise<void> | void {
    const found = this.bouts.get(s.id);
    if (!found) return;
    found.bout.match.cast(found.side, spell, this.deps.now());
    return this.report(found.bout);
  }

  /** The character gave up or lost the connection. */
  leave(s: Session): Promise<void> | void {
    this.stopLooking(s);
    const found = this.bouts.get(s.id);
    if (!found) return;
    found.bout.match.forfeit(found.side, this.deps.now());
    return this.report(found.bout);
  }

  /** Moves every fight on; returns the ones being saved. */
  tick(): Promise<void>[] {
    const now = this.deps.now();
    const closing: Promise<void>[] = [];
    for (const bout of new Set([...this.bouts.values()].map((v) => v.bout))) {
      bout.match.update(now);
      const { startsAt, endsAt } = bout.match;
      this.send(bout, { t: "arena_state", toStart: Math.max(0, startsAt - now), left: Math.max(0, endsAt - Math.max(now, startsAt)), fighters: bout.match.states(now) }, true);
      const work = this.report(bout);
      if (work) closing.push(work);
    }
    return closing;
  }

  /** Tells both what happened and closes the fight when it is over. */
  private report(bout: Bout): Promise<void> | void {
    for (const event of bout.match.takeEvents()) this.send(bout, event);
    if (bout.match.result && !bout.closed) return this.close(bout, bout.match.result);
  }

  private async close(bout: Bout, result: ArenaResult) {
    bout.closed = true;
    for (const s of bout.sides) this.bouts.delete(s.id);
    const [a, b] = [bout.match.statsOf(1), bout.match.statsOf(2)];
    let duel: Awaited<ReturnType<ArenaDuels["settleArena"]>> | null = null;
    // A fight nobody fought doesn't count: one that ended before it started, or without a single hit until the end.
    const fought = result.reason === "left" ? this.deps.now() >= bout.match.startsAt : result.totals.some((t) => t.hits > 0);
    try {
      if (fought) duel = await this.deps.duels!.settleArena(a, b, result);
    } catch (err) {
      this.deps.log.error({ err, players: [a.playerId, b.playerId] }, "arena result not saved");
    }
    this.send(bout, { t: "arena_end", winner: result.winner, reason: result.reason, counted: duel !== null, duel });
    for (const s of bout.sides) {
      s.dueling = false;
      if (this.deps.isHere(s)) this.deps.backToTown(s);
    }
    if (!duel) return;
    const names = [a.name, b.name] as const;
    this.deps.announce(result.winner === null
      ? `${names[0]} e ${names[1]} empataram na arena.`
      : `${names[result.winner - 1]} venceu ${names[2 - result.winner]} na arena.`);
  }

  private send(bout: Bout, message: ServerMessage, skippable = false) {
    const text = JSON.stringify(message);
    for (const s of bout.sides) if (this.deps.isHere(s)) s.conn.sendText(text, skippable);
  }
}
