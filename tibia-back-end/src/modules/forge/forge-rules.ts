import { QUALITY_RULES, RARITIES } from "../inventory/item-quality.js";

/** The forge's numbers. The game only shows them; the server decides each try. */
export const FORGE_RULES = {
  maxTier: 10,
  /** Gold to try the next tier; index 0 is the try from +0 to +1. */
  costs: [300, 600, 1200, 2000, 3000, 3500, 4000, 4500, 5000, 6000],
  /** Dust for each try, from dismantled items (home_item.dust). */
  dust: [20, 50, 100, 200, 400, 450, 500, 550, 600, 700],
  /** Chance in percent that the try works; a failed try keeps the tier and the gold and the dust are spent. */
  chances: [100, 85, 70, 55, 40, 40, 35, 30, 30, 25],
  /** Each tier adds this share of the item's attack, defense and armor (at least 1). */
  bonusPerTier: 0.1,
  /** A piece whose item is at the highest tier can go up a rarity: it always works and the tier stays. */
  rarities: RARITIES,
  /** What going up to each rarity costs. */
  rarityCosts: {
    uncommon: { gold: 2000, dust: 300 },
    rare: { gold: 4000, dust: 600 },
    epic: { gold: 8000, dust: 1200 },
    legendary: { gold: 15000, dust: 2400 },
  },
  /** What a piece of each rarity gains, in percent; a new one never gives less than the piece had. */
  rarityBonus: QUALITY_RULES.bonusPercent,
} as const;

/** One number of an item with what its tier adds to it. */
export function forgedValue(base: number, tier = 0): number {
  return base > 0 && tier > 0 ? base + Math.max(1, Math.round(base * FORGE_RULES.bonusPerTier * tier)) : base;
}
