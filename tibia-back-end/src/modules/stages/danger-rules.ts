import type { StageDanger } from "./stage.repository.js";

/**
 * Danger levels: enough wins in a stage open its danger, and from there each
 * level cleared opens the next one.
 * The game makes monsters stronger and leave more experience; the server
 * checks which levels are open and pays the extra gems.
 */
export const DANGER_RULES = {
  /** The strongest stage is of level 120: the last levels are for characters far above it. */
  maxLevel: 10,
  /** Wins in the stage, at any level, before its danger opens. */
  winsToOpen: 8,
  monsterHealthPerLevel: 0.3,
  monsterDamagePerLevel: 0.15,
  experiencePerLevel: 0.25,
  gemsPerLevel: 2,
} as const;

/**
 * The highest level a character may play in a stage, 0 for normal only. Who
 * had cleared a danger level before the wins were asked for keeps what was open.
 */
export function highestOpen({ bestCleared, wins }: Pick<StageDanger, "bestCleared" | "wins">): number {
  if (bestCleared < 1 && wins < DANGER_RULES.winsToOpen) return 0;
  return Math.min(DANGER_RULES.maxLevel, bestCleared + 1);
}
