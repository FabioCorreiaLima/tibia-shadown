/**
 * The numbers the server checks the game against. They mirror the Godot
 * project: the town map is 1536 x 1280 with the spawn point at 784, 896, the
 * fastest walker moves 90 px/s and a dash reaches 250 px/s.
 */
import { DUEL_RULES } from "../modules/duels/duel.service.js";
import { TOWN_LAYOUT } from "./town-map.js";

export const WORLD_RULES = {
  town: {
    width: TOWN_LAYOUT.size[0], height: TOWN_LAYOUT.size[1],
    spawnX: TOWN_LAYOUT.spawn[0], spawnY: TOWN_LAYOUT.spawn[1],
  },
  /** Highest speed accepted, in pixels per second (dash plus some slack). */
  maxSpeed: 320,
  /** Extra distance forgiven, for network jitter; it comes back with time, not on every move. */
  moveSlack: 48,
  /** State broadcasts per second. */
  tickRate: 10,
  /** Move messages accepted per second before the extras are dropped. */
  maxMovesPerSecond: 30,
  /** Any message kind: above this per second the connection is closed. */
  maxMessagesPerSecond: 60,
  /** Largest message accepted, in bytes. */
  maxMessageBytes: 4096,
  chat: { maxLength: 120, burst: 5, windowMs: 5_000 },
  /**
   * The countdown before someone goes through the town portal. Everyone in
   * town sees it; it is only a notice, the stage is still entered and checked
   * with enter_stage. A few per window, so it can't be used to spam the town.
   */
  portal: { countdownSeconds: 3, burst: 3, windowMs: 10_000 },
  /** Hits on world-invasion monsters accepted per second (extras are dropped). */
  raidHits: { burst: 3, windowMs: 1_000 },
  /** Ranked duel invites: seconds to answer, and how many invites in a window. */
  duel: { inviteSeconds: DUEL_RULES.inviteSeconds, burst: 3, windowMs: 10_000 },
  /** Stage entries: each one opens a run in the database. */
  stageEntries: { burst: 6, windowMs: 30_000 },
  /** Seconds to say hello before the server hangs up. */
  helloTimeoutMs: 5_000,
  maxConnections: 500,
  /** Bytes waiting to be sent: past the first, a connection skips positions; past the second, it is closed. */
  slowBytes: 64 * 1024,
  stuckBytes: 1024 * 1024,
  /** Between pings. Hosting proxies drop quiet connections; one that missed a whole turn is gone. */
  pingMs: 25_000,
  /** How often the login of who is online is checked again (a ban, a password changed on the site). */
  sessionCheckMs: 60_000,
} as const;

export type WorldRules = typeof WORLD_RULES;
