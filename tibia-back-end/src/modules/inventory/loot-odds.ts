import { keyOfStage } from "../chests/chest-rules.js";
import { EXPERIENCE_RULES } from "../stages/run-experience.js";
import type { ItemCatalog } from "./bag.js";
import { EQUIPMENT_COLUMNS } from "./worn-gear.js";
import { rarityRank } from "./item-quality.js";
import type { LootTableItem, StageCreature } from "./loot-table.repository.js";

/**
 * How a stage drops items. Each monster has its own list (home_monsterloot);
 * which items of it can fall follows the level of the stage, not of the
 * character: monsters drop items around it, and the boss drops better ones.
 * The rare prizes of the highest bosses (migration 033) skip that rule.
 * Migration 030 fills the lists with the same level ranges.
 */
export const LOOT_RULES = {
  /** One monster in this many drops an item, give or take. */
  killsPerDropMin: 24,
  killsPerDropMax: 72,
  maxMonsterDrops: 6,
  /** Item levels, counted from the level of the stage. */
  monsterLevels: { below: 15, above: 3 },
  bossLevels: { below: 5, above: 10 },
  bossItems: 2,
  /**
   * The Wealth Duplex spell: each star makes every drop of the monsters this many
   * points in a hundred likelier to come twice. The game says the stars learned,
   * and nobody can say more than `steps`.
   */
  fortune: { steps: 5, chancePerStep: 2 },
  materialMin: 1,
  materialMax: 2,
  /**
   * Each danger level makes an item this much likelier for each step of
   * home_item.rarity, which says how hard the item is to find. The rarity the
   * player sees is the piece's own, rolled in item-quality.ts.
   */
  dangerPerRarity: 0.15,
  /**
   * The chance that a drop is a legendary from outside the lists: the bosses from
   * one stage on, the monsters from a higher one. It takes legendaries up to
   * `levelsAbove` the stage that a character can grow into; the highest ones stay
   * with the bosses of migration 033.
   */
  legendary: {
    levelsAbove: 150,
    boss: { fromLevel: 50, chance: 0.03, perDanger: 0.01 },
    monster: { fromLevel: 100, chance: 0.01, perDanger: 0.003 },
  },
} as const;

/** An item a stage can drop and the share of the drops that are it (0 to 1). */
interface DropChance { id: string; chance: number }

export interface LootStage { id: string; levelRequired: number }

/** What a creature of this stage can drop, with the weight of each item. */
export function itemsFor(catalog: ItemCatalog, creature: StageCreature, stage: LootStage, danger: number): LootTableItem[] {
  const range = creature.boss ? LOOT_RULES.bossLevels : LOOT_RULES.monsterLevels;
  const stageLevel = Math.max(1, stage.levelRequired);
  const level = (i: LootTableItem) => catalog[i.id]!.level || 1;
  const known = creature.items.filter((i) => catalog[i.id] && i.weight > 0);
  const prizes = known.filter((i) => i.anyLevel);
  const reachable = known.filter((i) => !i.anyLevel && level(i) <= stageLevel + range.above);
  const near = reachable.filter((i) => level(i) >= stageLevel - range.below);
  // Few items around this level (or none): take whatever is below it.
  const pool = [...(near.length > 0 ? near : reachable), ...prizes].map((i) => ({
    ...i, weight: i.weight * (1 + danger * LOOT_RULES.dangerPerRarity * rarityRank(catalog[i.id]!.rarity)),
  }));
  return withLegendaries(pool, catalog, stageLevel, danger, creature.boss ? LOOT_RULES.legendary.boss : LOOT_RULES.legendary.monster);
}

/** The materials the boss of this stage always leaves. */
export function stageMaterials(catalog: ItemCatalog, stageId: string): string[] {
  return Object.entries(catalog)
    .filter(([, item]) => item.type === "material" && item.drops_in?.includes(stageId))
    .map(([id]) => id);
}

/** The key of a chest the boss of this stage can leave, and its chance. */
export function stageKey(catalog: ItemCatalog, stage: LootStage, danger: number): DropChance | null {
  const key = keyOfStage(stage.levelRequired, danger);
  return catalog[key.id] ? key : null;
}

/** The list with the legendaries of this stage, which together come out as often as the rule says. */
function withLegendaries(pool: LootTableItem[], catalog: ItemCatalog, stageLevel: number, danger: number,
    rule: { fromLevel: number; chance: number; perDanger: number }): LootTableItem[] {
  if (stageLevel < rule.fromLevel || pool.length === 0) return pool;
  const listed = new Set(pool.map((i) => i.id));
  const highest = Math.min(stageLevel + LOOT_RULES.legendary.levelsAbove, EXPERIENCE_RULES.maxLevel);
  const extra = Object.entries(catalog).filter(([id, item]) => item.rarity === "legendary" && item.slot in EQUIPMENT_COLUMNS
    && item.slot !== "ammo" && (item.level || 1) <= highest && !listed.has(id));
  const chance = rule.chance + rule.perDanger * danger;
  const weight = sumWeights(pool) * chance / (1 - chance) / extra.length;
  return [...pool, ...extra.map(([id]) => ({ id, weight, min: 1, max: 1 }))];
}

export function sumWeights(pool: { weight: number }[]): number {
  return pool.reduce((sum, p) => sum + p.weight, 0);
}

/** The share of the drops each item is, rarest first. */
export function chances(pool: LootTableItem[]): DropChance[] {
  const total = sumWeights(pool);
  return pool.map(({ id, weight }) => ({ id, chance: weight / total })).sort((a, b) => a.chance - b.chance);
}
