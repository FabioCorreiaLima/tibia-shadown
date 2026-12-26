import { GOLD_RULES } from "../gold/gold.service.js";
import type { Rarity } from "../inventory/item-quality.js";
import { EXPERIENCE_RULES, stageShare } from "../stages/run-experience.js";

/**
 * Offline time: the character leaves the town to train at the camp or to hunt
 * in a stage and earns by the hour, with the game open or closed. Training pays
 * training points only; hunting pays experience, gold and what the monsters
 * drop, more in the harder stages. Both are much slower than playing, stop counting after a
 * while and keep the character away from everything else until they end.
 */
const IDLE_TRAINING_RULES = {
  /** Ending sooner than this gives nothing. */
  minMinutes: 10,
  training: { trainingPerHour: 5, maxHours: 12 },
  hunt: {
    maxHours: 8,
    killsPerHour: 20,
    experiencePerKill: EXPERIENCE_RULES.experiencePerKill,
    goldPerKill: GOLD_RULES.perKill,
    /** The best rarity a piece can have, by the level of the stage. */
    bestRarity: [[1, "uncommon"], [20, "rare"], [50, "epic"], [100, "legendary"]] satisfies readonly (readonly [number, Rarity])[],
  },
} as const;

/** What an hour pays and how long it counts. The game counts on with these numbers. */
interface OfflinePace {
  trainingPerHour: number;
  experiencePerHour: number;
  goldPerHour: number;
  killsPerHour: number;
  maxHours: number;
  minMinutes: number;
}

/** The pace of a hunt in a stage of this level or, with null, of the training. */
export function paceOf(stageLevel: number | null): OfflinePace {
  const { training, hunt, minMinutes } = IDLE_TRAINING_RULES;
  if (stageLevel === null) return { ...training, experiencePerHour: 0, goldPerHour: 0, killsPerHour: 0, minMinutes };
  const share = stageShare(stageLevel);
  return {
    trainingPerHour: 0,
    experiencePerHour: hunt.killsPerHour * hunt.experiencePerKill * share,
    goldPerHour: hunt.killsPerHour * hunt.goldPerKill * share,
    killsPerHour: hunt.killsPerHour,
    maxHours: hunt.maxHours,
    minMinutes,
  };
}

/** What this long away earned: nothing before the minimum, no more after the cap. */
export function gainsOf(elapsedMs: number, pace: OfflinePace) {
  const seconds = Math.min(Math.max(0, Math.floor(elapsedMs / 1000)), pace.maxHours * 3600);
  const hours = seconds < pace.minMinutes * 60 ? 0 : seconds / 3600;
  return {
    training: Math.floor(hours * pace.trainingPerHour),
    experience: Math.floor(hours * pace.experiencePerHour),
    gold: Math.floor(hours * pace.goldPerHour),
    kills: Math.floor(hours * pace.killsPerHour),
  };
}

export function bestRarityAt(stageLevel: number): Rarity {
  return IDLE_TRAINING_RULES.hunt.bestRarity.findLast(([from]) => from <= Math.max(1, stageLevel))![1];
}
