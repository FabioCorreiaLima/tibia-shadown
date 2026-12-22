import { canHaveQuality } from "../inventory/item-quality.js";
import { EXPERIENCE_RULES } from "../stages/run-experience.js";
import type { ContentItem } from "../content/content.repository.js";

export interface ChestRule {
  title: string;
  /** The item that opens it and is spent. */
  key: string;
  /** Its key falls from the bosses of the stages from this level on, up to the next chest's. */
  fromStageLevel: number;
  /**
   * Chance in percent that the boss leaves the key. Lower for the highest
   * chests: a merchant pays 200,000 for one piece of the last one.
   */
  keyChance: number;
  gold: readonly [number, number];
  dust: readonly [number, number];
  /** The equipment inside has a level in this range. */
  itemLevels: readonly [number, number];
  /** Chance in percent of each rarity of the piece; they add up to 100. */
  rarities: Readonly<Record<string, number>>;
}

/**
 * The chests of the banker. Each opening gives gold, dust and one piece of
 * equipment of any vocation and level of the chest: what the character can't
 * wear is for the players' market.
 */
export const CHEST_RULES = {
  /** Each danger level makes a key this much likelier, as a share of its chance. */
  keyChancePerDanger: 0.2,
  chests: {
    wood: {
      title: "Baú de madeira", key: "chave_de_madeira", fromStageLevel: 1, keyChance: 30,
      gold: [30, 90], dust: [5, 20], itemLevels: [1, 24], rarities: { common: 40, uncommon: 45, rare: 15 },
    },
    iron: {
      title: "Baú de ferro", key: "chave_de_ferro", fromStageLevel: 20, keyChance: 30,
      gold: [50, 150], dust: [10, 30], itemLevels: [25, 49], rarities: { common: 25, uncommon: 45, rare: 30 },
    },
    bronze: {
      title: "Baú de bronze", key: "chave_de_bronze", fromStageLevel: 40, keyChance: 30,
      gold: [150, 400], dust: [40, 100], itemLevels: [50, 100], rarities: { uncommon: 15, rare: 55, epic: 30 },
    },
    silver: {
      title: "Baú de prata", key: "chave_de_prata", fromStageLevel: 60, keyChance: 30,
      gold: [400, 1000], dust: [100, 250], itemLevels: [101, 200], rarities: { epic: 88, legendary: 12 },
    },
    gold: {
      title: "Baú de ouro", key: "chave_de_ouro", fromStageLevel: 90, keyChance: 10,
      gold: [1000, 2000], dust: [200, 400], itemLevels: [201, 300], rarities: { epic: 82, legendary: 18 },
    },
    platinum: {
      title: "Baú de platina", key: "chave_de_platina", fromStageLevel: 120, keyChance: 4,
      gold: [2000, 4000], dust: [400, 800], itemLevels: [301, EXPERIENCE_RULES.maxLevel], rarities: { epic: 75, legendary: 25 },
    },
  } satisfies Record<string, ChestRule> as Record<string, ChestRule>,
} as const;

/** The key the boss of a stage of this level can leave, and its chance (0 to 1). */
export function keyOfStage(level: number, danger = 0): { id: string; chance: number } {
  const open = Object.values(CHEST_RULES.chests).filter((c) => level >= c.fromStageLevel);
  const chest = open.at(-1) ?? CHEST_RULES.chests.wood!;
  return { id: chest.key, chance: Math.min(1, (chest.keyChance / 100) * (1 + CHEST_RULES.keyChancePerDanger * danger)) };
}

/** The equipment this chest can hold. */
export function chestItems(items: Record<string, ContentItem>, chest: ChestRule): string[] {
  const [low, high] = chest.itemLevels;
  return Object.keys(items).filter((id) => {
    const item = items[id]!;
    const level = item.level || 1;
    return canHaveQuality(item) && level >= low && level <= high;
  });
}
