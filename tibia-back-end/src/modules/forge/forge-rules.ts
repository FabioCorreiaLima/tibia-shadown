/** Rarities of the items, from the lowest (home_item.rarity). */
export const RARITIES = ["common", "uncommon", "rare", "epic", "legendary"] as const;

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
  /** An item at the highest tier can go up a rarity: it always works and the tier stays. */
  rarities: RARITIES,
  /** What going up to each rarity costs. */
  rarityCosts: {
    uncommon: { gold: 2000, dust: 300 },
    rare: { gold: 4000, dust: 600 },
    epic: { gold: 8000, dust: 1200 },
    legendary: { gold: 15000, dust: 2400 },
  },
  /** Each rarity gained adds this share of the item's attack, defense and armor. */
  bonusPerRarity: 0.25,
} as const;

type RaisedRarity = keyof typeof FORGE_RULES.rarityCosts;

/** What one item gained at the forge. */
export interface Forged {
  tier: number;
  /** Rarities gained over the item's own. */
  raised: number;
}

/** The rarity after the item's, counting the ones it gained; null for a legendary. */
export function nextRarity(rarity: string, raised: number): RaisedRarity | null {
  const at = Math.max(0, RARITIES.indexOf(rarity as (typeof RARITIES)[number]));
  return (RARITIES[at + raised + 1] as RaisedRarity | undefined) ?? null;
}

/** One number of an item with what the forge added to it. */
export function forgedValue(base: number, forged: Forged | undefined): number {
  if (base <= 0 || !forged) return base;
  const share = FORGE_RULES.bonusPerTier * forged.tier + FORGE_RULES.bonusPerRarity * forged.raised;
  return share > 0 ? base + Math.max(1, Math.round(base * share)) : base;
}
