/**
 * How the server turns a finished run into experience. The game shows the
 * same growth with its experience vials, but only the server's numbers count.
 */
export const EXPERIENCE_RULES = {
  /** Level L needs L × this much experience to reach L + 1 (the game's rule). */
  experiencePerLevelStep: 5,
  /** A hunt has some 800 monsters (GROUP in the game's enemy_manager.gd): more of them, less for each. */
  experiencePerKill: 0.225,
  /** A stage pays its first share once more for every this many levels it asks for. */
  levelsPerShare: 40,
  /** No character grows past this level from runs. The highest items ask for exactly this much. */
  maxLevel: 400,
} as const;

/** How many times the pay of the first stages one of this level gives. */
export function stageShare(stageLevel: number): number {
  return 1 + Math.max(0, stageLevel - 1) / EXPERIENCE_RULES.levelsPerShare;
}

/** Experience a run is worth: the capped kills, made bigger by the level of the stage and by the danger. */
export function runExperience(kills: number, stageLevel: number, danger: number, experiencePerDangerLevel: number): number {
  const safeKills = Math.max(0, Math.floor(kills));
  const safeDanger = Math.max(0, Math.floor(danger));
  return Math.round(safeKills * EXPERIENCE_RULES.experiencePerKill * stageShare(stageLevel) * (1 + experiencePerDangerLevel * safeDanger));
}

export interface LevelProgress {
  level: number;
  /** Experience inside the current level, as the game shows it. */
  experience: number;
  levelsGained: number;
}

/** Experience a character of this level needs for the next one. */
export function experienceForLevel(level: number): number {
  return level * EXPERIENCE_RULES.experiencePerLevelStep;
}

/** Adds experience to a level, carrying what is left over into the next level. */
export function applyExperience(level: number, experience: number, gained: number): LevelProgress {
  let lvl = Math.max(1, Math.floor(level));
  let exp = Math.max(0, Math.floor(experience)) + Math.max(0, Math.floor(gained));
  let levelsGained = 0;
  while (lvl < EXPERIENCE_RULES.maxLevel && exp >= experienceForLevel(lvl)) {
    exp -= experienceForLevel(lvl);
    lvl += 1;
    levelsGained += 1;
  }
  if (lvl >= EXPERIENCE_RULES.maxLevel) exp = Math.min(exp, experienceForLevel(lvl) - 1);
  return { level: lvl, experience: exp, levelsGained };
}
