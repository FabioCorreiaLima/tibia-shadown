import type { Player } from "../modules/players/player.types.js";
import type { Mover } from "./movement.js";
import type { PublicPlayer, ServerMessage } from "./protocol.js";
import { RateWindow } from "./rate-window.js";
import type { WorldRules } from "./world-rules.js";

/** The socket as the world sees it: something to send to and to close. */
export interface Connection {
  send(message: ServerMessage): void;
  /**
   * Sends a message already turned into text, so one text serves a whole room.
   * With `skippable`, a connection that is behind skips it and answers false.
   */
  sendText(text: string, skippable?: boolean): boolean;
  close(code: number, reason: string): void;
}

export const TOWN = "town";
/** Where the boss of the world invasion is fought. */
export const RAID_ARENA = "raid_arena";
export const stageRoom = (stageId: string) => `stage:${stageId}`;

/** A character online now. */
export interface Session extends Mover {
  id: number;
  accountId: number;
  name: string;
  vocation: string;
  /** Outfit worn (home_outfit key; "" for the adventurer's outfit). */
  outfit: string;
  level: number;
  conn: Connection;
  room: string;
  /** True when the last positions didn't reach a connection that was behind. */
  missedState: boolean;
  moves: RateWindow;
  chat: RateWindow;
  raidHits: RateWindow;
  duelInvites: RateWindow;
  stageEntries: RateWindow;
  /** Training or hunting offline: nobody sees this character and it does nothing in town. */
  away: boolean;
  dueling: boolean;
  /** Asked to enter a stage and waiting for it to open. */
  departing: boolean;
  guild: { id: number; name: string } | null;
  stage: { id: string; runId: string; danger: number } | null;
  /** The messages that use the database run one after the other; this is the last one, and how many have not finished. */
  lastAction: Promise<unknown>;
  waiting: number;
}

export function newSession(player: Player, conn: Connection, rules: WorldRules, now: number, away = false): Session {
  const window = (r: { burst: number; windowMs: number }) => new RateWindow(r.burst, r.windowMs);
  return {
    id: player.id,
    accountId: player.accountId,
    name: player.name,
    vocation: player.vocationName ?? "Knight",
    outfit: player.outfitName ?? "",
    level: player.level,
    conn,
    room: TOWN,
    x: rules.town.spawnX,
    y: rules.town.spawnY,
    dir: "down",
    anim: "idle",
    lastMoveAt: now,
    reach: rules.moveSlack,
    missedState: false,
    moves: new RateWindow(rules.maxMovesPerSecond, 1000),
    chat: window(rules.chat),
    raidHits: window(rules.raidHits),
    duelInvites: window(rules.duel),
    stageEntries: window(rules.stageEntries),
    away,
    dueling: false,
    departing: false,
    guild: null,
    stage: null,
    lastAction: Promise.resolve(),
    waiting: 0,
  };
}

/** A tenth of a pixel is enough to draw; the rest would only make each message longer. */
const shown = (at: number) => Math.round(at * 10) / 10;

/** What other players see of this one. */
export function publicView(s: Session): PublicPlayer {
  return { id: s.id, name: s.name, vocation: s.vocation, outfit: s.outfit, level: s.level, x: shown(s.x), y: shown(s.y), dir: s.dir, anim: s.anim };
}
