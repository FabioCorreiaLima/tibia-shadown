import type { StageRunResult } from "./stage.repository.js";

/** The limits a finished run is held to, whichever way it reaches the server. */
export interface RunLimits {
  /** Seconds the game must hold to clear an arena. */
  minClearSeconds: number;
  /** Upper bound on kills per second of play. */
  maxKillsPerSecond: number;
}

export const RUN_LIMITS: RunLimits = { minClearSeconds: 290, maxKillsPerSecond: 6 };

/**
 * Turns what the game says about a run into what gets recorded. The time comes
 * from the server's own clock; the game only says whether it believes the run
 * was cleared and how many monsters fell, and both are capped by that time.
 * Experience and gold are not taken from the game at all.
 */
export function settleRun(elapsedMs: number, claimedCleared: boolean, claimedKills: number,
    limits: RunLimits = RUN_LIMITS): StageRunResult {
  const timeSeconds = Math.max(0, Math.floor(elapsedMs / 1000));
  const cleared = claimedCleared && timeSeconds >= limits.minClearSeconds;
  const kills = Math.max(0, Math.min(Math.floor(claimedKills), Math.floor(timeSeconds * limits.maxKillsPerSecond)));
  const score = timeSeconds * 10 + (cleared ? 1000 : 0);
  return { cleared, timeSeconds, score, kills, experienceGained: 0, goldGained: 0 };
}
