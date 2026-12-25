import type { StageRunResult } from "./stage.repository.js";

/** Runs left open longer than this are forgotten. */
export const RUN_TTL_MS = 2 * 60 * 60 * 1000;

/** Seconds of hunting before the boss comes (the game's own clock). */
export const HUNT_SECONDS = 300;

/** The game can run this many times faster: the same hunt, with the same monsters, in half the time. */
const FASTEST = 2;

/** The limits a finished run is held to. */
const RUN_LIMITS = {
  /** Seconds the game must hold to clear an arena, with a little leeway. */
  minClearSeconds: (HUNT_SECONDS - 10) / FASTEST,
  /** Upper bound on kills per second of play. */
  maxKillsPerSecond: 6 * FASTEST,
  /** And in a whole run, however fast it went. */
  maxKills: 3_600,
  /** The hunt plus a long boss fight: time past this earns no kills and no score, so waiting pays nothing. */
  maxCountedSeconds: 2 * HUNT_SECONDS,
} as const;

/**
 * Turns what the game says about a run into what gets recorded. The time comes
 * from the server's own clock; the game only says whether it believes the run
 * was cleared and how many monsters fell, and both are capped by that time.
 * Experience and gold are not taken from the game at all.
 */
export function settleRun(elapsedMs: number, claimedCleared: boolean, claimedKills: number): StageRunResult {
  const timeSeconds = Math.max(0, Math.floor(elapsedMs / 1000));
  const counted = Math.min(timeSeconds, RUN_LIMITS.maxCountedSeconds);
  const cleared = claimedCleared && timeSeconds >= RUN_LIMITS.minClearSeconds;
  const kills = Math.max(0, Math.min(Math.floor(claimedKills), counted * RUN_LIMITS.maxKillsPerSecond, RUN_LIMITS.maxKills));
  const score = counted * 10 + (cleared ? 1000 : 0);
  return { cleared, timeSeconds, score, kills, experienceGained: 0, goldGained: 0 };
}
