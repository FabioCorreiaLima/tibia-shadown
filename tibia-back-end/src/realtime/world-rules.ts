/**
 * The numbers the server checks the game against. They mirror the Godot
 * project: the town map is 1536 x 1280 with the spawn point at 784, 896, the
 * fastest walker moves 90 px/s, a dash reaches 250 px/s, and an arena run
 * lasts 300 seconds before the stage counts as cleared.
 */
import { TOWN_LAYOUT } from "./town-map.js";

export const WORLD_RULES = {
  town: {
    width: TOWN_LAYOUT.size[0], height: TOWN_LAYOUT.size[1],
    spawnX: TOWN_LAYOUT.spawn[0], spawnY: TOWN_LAYOUT.spawn[1],
  },
  /** Highest speed accepted, in pixels per second (dash plus some slack). */
  maxSpeed: 320,
  /** Extra distance forgiven on each move, for network jitter. */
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
  duel: { inviteSeconds: 20, burst: 3, windowMs: 10_000 },
  /** Seconds the game must hold to clear an arena, with a little leeway. */
  minClearSeconds: 290,
  /** Upper bound on kills per second of play. */
  maxKillsPerSecond: 6,
  /** Seconds to say hello before the server hangs up. */
  helloTimeoutMs: 5_000,
  maxConnections: 500,
} as const;

export type WorldRules = typeof WORLD_RULES;
