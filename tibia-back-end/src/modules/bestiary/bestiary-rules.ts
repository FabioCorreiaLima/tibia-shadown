import { stageShare } from "../stages/run-experience.js";

interface BestiaryStep {
  /** Monsters of the kind to beat. */
  kills: number;
  /** Extra damage against it from here on, in percent. */
  damagePercent: number;
  /** Gold in the first stages; the later ones pay more, as they do for experience. */
  gold: number;
  gems: number;
}

/**
 * What a character gains for studying one kind of monster. The prizes are paid
 * once for each kind, so they stay under what those same hunts already give.
 */
export const BESTIARY_RULES = {
  steps: [
    { kills: 100, damagePercent: 1, gold: 50, gems: 1 },
    { kills: 500, damagePercent: 3, gold: 150, gems: 3 },
    { kills: 2_000, damagePercent: 5, gold: 400, gems: 6 },
  ] as readonly BestiaryStep[],
} as const;

/** How many steps these kills reached. */
export function stepsReached(kills: number): number {
  return BESTIARY_RULES.steps.filter((s) => kills >= s.kills).length;
}

/** The gold of a step for a monster first met in a stage of this level. */
export function stepGold(step: BestiaryStep, stageLevel: number): number {
  return Math.round((step.gold * stageShare(stageLevel)) / 5) * 5;
}

/**
 * The kills of each kind the server believes: only monsters of that stage, and
 * all together no more than the hunt was accepted with. A list that says more
 * is cut down in the same proportion.
 */
export function believedKills(claimed: Record<string, number>, residents: ReadonlySet<string>, accepted: number): Map<string, number> {
  const known = Object.entries(claimed).filter(([key, kills]) => residents.has(key) && kills > 0);
  const total = known.reduce((sum, [, kills]) => sum + kills, 0);
  const share = total > accepted ? accepted / total : 1;
  return new Map(known.map(([key, kills]) => [key, Math.floor(kills * share)] as const).filter(([, kills]) => kills > 0));
}
