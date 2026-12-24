/**
 * Danger levels: after clearing a stage at one level, the next one opens.
 * The game makes monsters stronger and leave more experience; the server
 * checks which levels are open and pays the extra gems.
 */
export const DANGER_RULES = {
  /** The strongest stage is of level 120: the last levels are for characters far above it. */
  maxLevel: 10,
  monsterHealthPerLevel: 0.3,
  monsterDamagePerLevel: 0.15,
  experiencePerLevel: 0.25,
  gemsPerLevel: 2,
} as const;
