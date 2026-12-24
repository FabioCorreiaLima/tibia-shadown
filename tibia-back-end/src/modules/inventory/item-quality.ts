import { indexAt } from "../../shared/chance.js";
import type { ContentItem } from "../content/content.repository.js";

/** Rarities a piece of equipment can have, from the lowest. */
export const RARITIES = ["common", "uncommon", "rare", "epic", "legendary"] as const;
export type Rarity = (typeof RARITIES)[number];
type BetterRarity = Exclude<Rarity, "common">;

/**
 * What makes one piece better than another of the same item. It belongs to the
 * piece (the rarity and bonus_* columns of its row), never to home_item: the
 * item itself is always the ordinary one. A common piece has no quality.
 */
export interface Quality {
  rarity: BetterRarity;
  /** Added to the item's own attack. */
  attack: number;
  /** Added to the item's defense or armor, whichever it has. */
  defense: number;
}

/** One rule for every monster and item, so a new one needs nothing here. */
export const QUALITY_RULES = {
  /** Out of 100 pieces dropped by monsters at normal danger. */
  weights: { common: 60, uncommon: 25, rare: 10, epic: 4, legendary: 1 },
  /** Luck makes each rarity this much likelier per step above common. */
  luck: { boss: 0.5, perDanger: 0.15 },
  /** How much of the item's attack, defense and armor the piece gains, in percent. */
  bonusPercent: { uncommon: [5, 10], rare: [10, 20], epic: [20, 30], legendary: [30, 45] },
} as const satisfies { weights: Record<Rarity, number>; luck: object; bonusPercent: Record<BetterRarity, readonly [number, number]> };

type Roll = (max: number) => number;

export function lootLuck(danger: number, boss: boolean): number {
  return QUALITY_RULES.luck.perDanger * danger + (boss ? QUALITY_RULES.luck.boss : 0);
}

/** The weight of each rarity with this luck, in the order of RARITIES. */
function weightsOf(luck: number): number[] {
  return RARITIES.map((rarity, rank) => Math.round(QUALITY_RULES.weights[rarity] * (1 + luck * rank) * 100));
}

/** The chance (0 to 1) of each rarity, to show the player. */
export function qualityOdds(luck: number): Record<Rarity, number> {
  const weights = weightsOf(luck);
  const total = weights.reduce((sum, w) => sum + w, 0);
  return Object.fromEntries(RARITIES.map((rarity, i) => [rarity, weights[i]! / total])) as Record<Rarity, number>;
}

/** Only equipment with a number to improve has rarities; arrows come in stacks and don't. */
export function canHaveQuality(item: ContentItem | undefined): boolean {
  return !!item && item.slot !== "" && item.slot !== "ammo" && ((item.attack ?? 0) > 0 || (item.defense ?? 0) > 0 || (item.armor ?? 0) > 0);
}

/** The quality of a piece that just dropped, never above `best`; undefined for a common one. */
export function rollQuality(item: ContentItem | undefined, luck: number, roll: Roll, best: Rarity = "legendary"): Quality | undefined {
  if (!canHaveQuality(item)) return undefined;
  const weights = weightsOf(luck).slice(0, RARITIES.indexOf(best) + 1);
  const rank = indexAt(weights, roll(weights.reduce((sum, w) => sum + w, 0)));
  return qualityOf(item!, RARITIES[rank]!, roll);
}

/** A piece of this rarity, with its bonus rolled. Never less than `before`, plus one on each number it has. */
export function qualityOf(item: ContentItem, rarity: string, roll: Roll, before?: Quality): Quality | undefined {
  const rank = RARITIES.indexOf(rarity as Rarity);
  if (rank < 1) return undefined;
  const better = rarity as BetterRarity;
  const [low, high] = QUALITY_RULES.bonusPercent[better];
  const percent = low + roll(high - low + 1);
  // On small numbers the share rounds to nothing, so each rarity is worth at least its rank.
  const gain = (base: number, had: number) => (base > 0 ? Math.max(rank, had + 1, Math.round((base * percent) / 100)) : 0);
  return {
    rarity: better,
    attack: gain(item.attack ?? 0, before?.attack ?? 0),
    defense: gain((item.defense ?? 0) || (item.armor ?? 0), before?.defense ?? 0),
  };
}

/** The rarity after this one; null for a legendary. */
export function nextRarity(rarity: Rarity): BetterRarity | null {
  return (RARITIES[RARITIES.indexOf(rarity) + 1] as BetterRarity | undefined) ?? null;
}

export function rarityRank(rarity: string): number {
  return Math.max(0, RARITIES.indexOf(rarity as Rarity));
}
