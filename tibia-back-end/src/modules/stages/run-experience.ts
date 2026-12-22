/**
 * How the server turns a finished run into experience. The game shows the
 * same growth with its experience vials, but only the server's numbers count.
 */
export const EXPERIENCE_RULES = {
  /** Level L needs L × this much experience to reach L + 1 (the game's rule). */
  experiencePerLevelStep: 5,
  /** On average about this share of monsters leave a vial worth 1. */
  experiencePerKill: 0.45,
  /** No character grows past this level from runs. The highest items ask for exactly this much. */
  maxLevel: 400,
} as const;

/** Experience a run is worth: the capped kills, made bigger by the danger level. */
export function runExperience(kills: number, danger: number, experiencePerDangerLevel: number): number {
  const safeKills = Math.max(0, Math.floor(kills));
  const safeDanger = Math.max(0, Math.floor(danger));
  return Math.round(safeKills * EXPERIENCE_RULES.experiencePerKill * (1 + experiencePerDangerLevel * safeDanger));
}

export interface LevelProgress {
  level: number;
  /** Experience inside the current level, as the game shows it. */
  experience: number;
  levelsGained: number;
}

/** Adds experience to a level, carrying what is left over into the next level. */
export function applyExperience(level: number, experience: number, gained: number): LevelProgress {
  let lvl = Math.max(1, Math.floor(level));
  let exp = Math.max(0, Math.floor(experience)) + Math.max(0, Math.floor(gained));
  let levelsGained = 0;
  while (lvl < EXPERIENCE_RULES.maxLevel && exp >= lvl * EXPERIENCE_RULES.experiencePerLevelStep) {
    exp -= lvl * EXPERIENCE_RULES.experiencePerLevelStep;
    lvl += 1;
    levelsGained += 1;
  }
  if (lvl >= EXPERIENCE_RULES.maxLevel) exp = Math.min(exp, lvl * EXPERIENCE_RULES.experiencePerLevelStep - 1);
  return { level: lvl, experience: exp, levelsGained };
}
