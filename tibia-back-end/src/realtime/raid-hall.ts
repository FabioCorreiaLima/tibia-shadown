import type { StaminaView } from "../modules/stamina/stamina.service.js";
import { AppError } from "../shared/errors.js";
import type { Log } from "../shared/log.js";
import type { ServerMessage } from "./protocol.js";
import { RAID_ARENA, TOWN, type Session } from "./session.js";
import type { RaidPayout } from "./raid-rules.js";
import { WorldRaid, type RaidEnd } from "./world-raid.js";

/** Pays one helper of a finished invasion and wears down their gear; `ref` keeps it to once per invasion, null when it was already paid. */
export type RaidPay = (playerId: number, gold: number, gems: number, ref: string) =>
  Promise<{ goldBalance: number | null; gemsBalance: number | null; gear?: unknown } | null>;

/** The price of facing the boss: taken on the way in, given back when the portal closed meanwhile. */
export interface RaidFee {
  take(s: Session): Promise<StaminaView>;
  giveBack(s: Session): Promise<StaminaView>;
}

interface HallDeps {
  pay: RaidPay | null;
  fee: RaidFee | null;
  isHere: (s: Session) => boolean;
  sessionOf: (playerId: number) => Session | undefined;
  /** Can go in now: in town, not leaving, not in a duel. */
  free: (s: Session) => boolean;
  inRoom: (room: string) => Session[];
  broadcast: (room: string, message: ServerMessage) => void;
  /** Takes the character out of town, into the room of the boss. */
  enter: (s: Session, room: string, at: readonly [number, number]) => void;
  backToTown: (s: Session) => void;
  now: () => number;
  log: Log;
}

/** Helpers paid at the same time: enough for nobody to wait long, few enough to leave connections for the rest of the game. */
const PAID_AT_ONCE = 4;

/** The world invasion as the players live it: the monsters in the square, then the boss behind a portal. */
export class RaidHall {
  private readonly raid = new WorldRaid();
  /** The blows of each room that it has not seen yet. */
  private readonly blows = new Map<string, [number, number][]>();

  constructor(private readonly deps: HallDeps) {}

  get ground() {
    return this.raid.arena.rules.ground;
  }

  /** Tells someone who just came to town what is going on. */
  greet(s: Session) {
    if (this.raid.active) s.conn.send({ t: "raid_state", ...this.raid.view() });
  }

  /** Starts or ends the invasion on time, walks the boss and tells what changed. Returns the payments under way. */
  tick(): Promise<void> | void {
    const now = this.deps.now();
    const { started, ended } = this.raid.update(now, this.deps.inRoom(TOWN).filter((s) => !s.away).length);
    if (started) {
      const v = this.raid.view();
      this.deps.broadcast(TOWN, { t: "raid_start", endsAt: v.endsAt, count: v.invaders.length });
    }
    const paying = ended && this.finish(ended);
    this.raid.arena.walk(now, this.deps.inRoom(RAID_ARENA));
    this.tellChanges();
    return paying;
  }

  private tellChanges() {
    for (const [room, blows] of this.blows) this.deps.broadcast(room, { t: "raid_blows", blows });
    this.blows.clear();
    if (this.raid.dirty) {
      this.raid.dirty = false;
      this.deps.broadcast(TOWN, { t: "raid_state", ...this.raid.view() });
    }
    const { arena } = this.raid;
    const boss = arena.view();
    if (!arena.dirty || !boss) return;
    arena.dirty = false;
    this.deps.broadcast(RAID_ARENA, { t: "raid_boss", x: Math.round(boss.x), y: Math.round(boss.y), hp: boss.hp, max: boss.max });
  }

  /**
   * A hit on a monster or on the boss. The server checks where the character
   * stands and how hard they hit; the next tick tells everyone.
   */
  hit(s: Session, id: number): Promise<void> | void {
    if (!this.raid.active || (s.room !== TOWN && s.room !== RAID_ARENA)) return;
    if (!s.raidHits.hit(this.deps.now())) return;
    const { dealt, ended } = s.room === TOWN ? this.raid.hit(s.id, s.level, id, s.x, s.y) : this.raid.hitBoss(s.id, s.level, id, s.x, s.y);
    if (dealt > 0) this.blows.set(s.room, [...(this.blows.get(s.room) ?? []), [s.id, id]]);
    if (ended) return this.finish(ended);
  }

  /** Through the red portal. The first time against each boss takes stamina; coming back after a fall is free. */
  async enterArena(s: Session) {
    const { arena, rules } = this.raid;
    if (!arena.isOpen) throw portalClosed();
    if (!this.deps.free(s)) throw new AppError("You can't enter the portal now", 409, "RAID_NOT_FREE");
    const [px, py] = rules.portal;
    if (Math.hypot(s.x - px, s.y - py) > rules.portalRange) throw new AppError("Come closer to the portal", 422, "RAID_PORTAL_FAR");
    // No duel or hunt can start while the stamina is being taken.
    s.departing = true;
    try {
      const boss = arena.view()!;
      let stamina: StaminaView | null = null;
      if (!arena.knows(s.id)) {
        stamina = await this.deps.fee?.take(s) ?? null;
        if (!this.deps.isHere(s) || arena.view()?.id !== boss.id) {
          await this.deps.fee?.giveBack(s);
          throw portalClosed();
        }
      }
      this.raid.welcome(s.id, s.level);
      this.deps.enter(s, RAID_ARENA, arena.rules.entry);
      const { width, height, walls } = this.ground;
      s.conn.send({
        t: "raid_arena_entered", ...arena.view()!, endsAt: this.raid.view().endsAt, stamina,
        you: { x: s.x, y: s.y }, map: { width, height, walls },
      });
    } finally {
      s.departing = false;
    }
  }

  /** Fell or walked out; the portal stays open for them. */
  leaveArena(s: Session) {
    if (s.room === RAID_ARENA) this.deps.backToTown(s);
  }

  /** Tells everyone how it went, brings the fighters home and pays whoever helped. */
  private async finish(end: RaidEnd) {
    this.deps.broadcast(TOWN, { t: "raid_end", won: end.won });
    this.deps.broadcast(RAID_ARENA, { t: "raid_end", won: end.won });
    for (const s of this.deps.inRoom(RAID_ARENA)) this.deps.backToTown(s);
    this.tellChanges();
    if (!this.deps.pay) return;
    const waiting = [...end.payouts];
    const payNext = async () => {
      for (let p = waiting.shift(); p; p = waiting.shift()) await this.payOut(p, end.ref);
    };
    await Promise.all(Array.from({ length: PAID_AT_ONCE }, payNext));
  }

  private async payOut({ playerId, gold, gems }: RaidPayout, ref: string) {
    try {
      const paid = await this.deps.pay!(playerId, gold, gems, ref);
      if (paid) this.deps.sessionOf(playerId)?.conn.send({ t: "raid_reward", gold, gems, ...paid });
    } catch (err) {
      // One failed payment must not stop the others.
      this.deps.log.error({ err, playerId, ref }, "raid reward not paid");
    }
  }
}

const portalClosed = () => new AppError("The invasion portal is closed", 409, "RAID_PORTAL_CLOSED");
