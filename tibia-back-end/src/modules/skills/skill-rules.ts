/** What training points raise: how hard a character hits and how much it stands. */
export const SKILLS = ["attack", "defense"] as const;
export type Skill = (typeof SKILLS)[number];

/**
 * Training points come from the stages, the training camp and the missions, and
 * only raise attack and defense. Each step costs more than the one before, so
 * the last ones take months: they add to the gear, never replace it.
 */
export const SKILL_RULES = {
  /** The value every character is created with; each step is one more. */
  start: 10,
  steps: 50,
  firstCost: 10,
  costGrowth: 5,
  /** What a step gives, in percent: more damage caused, less damage taken. */
  percentPerStep: { attack: 0.5, defense: 0.3 },
  /** A stage: one point for so many monsters, more for the win and for the danger. */
  killsPerPoint: 40,
  clearedPoints: 10,
  dangerShare: 0.1,
} as const;

/** The steps a skill has gone up; the old site may have left other values there. */
export function stepsOf(value: number): number {
  return Math.min(SKILL_RULES.steps, Math.max(0, Math.floor(value) - SKILL_RULES.start));
}

/** Points the next step asks for; null at the top. */
export function nextCost(value: number): number | null {
  const step = stepsOf(value);
  return step >= SKILL_RULES.steps ? null : SKILL_RULES.firstCost + SKILL_RULES.costGrowth * step;
}

export function skillPercent(skill: Skill, value: number): number {
  return Math.round(stepsOf(value) * SKILL_RULES.percentPerStep[skill] * 10) / 10;
}

/** Points a finished run is worth. */
export function runPoints(kills: number, cleared: boolean, danger: number): number {
  const points = Math.max(0, kills) / SKILL_RULES.killsPerPoint + (cleared ? SKILL_RULES.clearedPoints : 0);
  return Math.floor(points * (1 + SKILL_RULES.dangerShare * danger));
}
