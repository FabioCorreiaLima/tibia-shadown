import { EXPERIENCE_RULES } from "../stages/run-experience.js";
import type { ContentItem } from "../content/content.repository.js";

export interface ChestRule {
  title: string;
  /** The item that opens it and is spent. */
  key: string;
  /** Its key falls from the bosses of the stages from this level on, up to the next chest's. */
  fromStageLevel: number;
  gold: readonly [number, number];
  dust: readonly [number, number];
  /** The equipment inside has a level in this range. */
  itemLevels: readonly [number, number];
  /** Chance in percent of each rarity; they add up to 100. */
  rarities: Readonly<Record<string, number>>;
}

/** The chests of the banker. Each opening gives gold, dust and one item the character's vocation can wear. */
export const CHEST_RULES = {
  /** Chance in percent that a boss leaves the key of its stage's chest, and what each danger level adds. */
  keyChance: 30,
  keyChancePerDanger: 6,
  chests: {
    bronze: {
      title: "Baú de bronze", key: "chave_de_bronze", fromStageLevel: 1,
      gold: [50, 150], dust: [10, 30], itemLevels: [1, 40], rarities: { common: 30, uncommon: 45, rare: 25 },
    },
    silver: {
      title: "Baú de prata", key: "chave_de_prata", fromStageLevel: 30,
      gold: [150, 400], dust: [40, 100], itemLevels: [20, 120], rarities: { uncommon: 15, rare: 55, epic: 30 },
    },
    gold: {
      title: "Baú de ouro", key: "chave_de_ouro", fromStageLevel: 60,
      gold: [400, 1000], dust: [100, 250], itemLevels: [60, EXPERIENCE_RULES.maxLevel], rarities: { epic: 88, legendary: 12 },
    },
  } satisfies Record<string, ChestRule> as Record<string, ChestRule>,
} as const;

/** The key the boss of a stage of this level can leave. */
export function keyOfStage(level: number): string {
  const open = Object.values(CHEST_RULES.chests).filter((c) => level >= c.fromStageLevel);
  return (open.at(-1) ?? CHEST_RULES.chests.bronze!).key;
}

/** The items of one rarity this chest can hold for a vocation. */
export function chestItems(items: Record<string, ContentItem>, chest: ChestRule, rarity: string, vocation: string): string[] {
  const [low, high] = chest.itemLevels;
  return Object.keys(items).filter((id) => {
    const item = items[id]!;
    const level = item.level || 1;
    return item.slot !== "" && item.slot !== "ammo" && item.slot !== "backpack" && item.rarity === rarity
      && level >= low && level <= high && (item.vocations.length === 0 || item.vocations.includes(vocation));
  });
}
