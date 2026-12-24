import { between, indexAt, randomRoll, type Roll } from "../../shared/chance.js";
import { keyOfStage } from "../chests/chest-rules.js";
import type { ContentService } from "../content/content.service.js";
import { EXPERIENCE_RULES } from "../stages/run-experience.js";
import { EQUIPMENT_COLUMNS, type BagStack, type ItemCatalog } from "./bag.js";
import { lootLuck, qualityOdds, rarityRank, rollQuality, type Rarity } from "./item-quality.js";
import type { LootTableItem, LootTableRepository, StageCreature } from "./loot-table.repository.js";

/**
 * How a stage drops items. Each monster has its own list (home_monsterloot);
 * which items of it can fall follows the level of the stage, not of the
 * character: monsters drop items around it, and the boss drops better ones.
 * The rare prizes of the highest bosses (migration 033) skip that rule.
 * Migration 030 fills the lists with the same level ranges.
 */
export const LOOT_RULES = {
  /** One monster in this many drops an item, give or take. */
  killsPerDropMin: 12,
  killsPerDropMax: 36,
  maxMonsterDrops: 6,
  /** Item levels, counted from the level of the stage. */
  monsterLevels: { below: 15, above: 3 },
  bossLevels: { below: 5, above: 10 },
  bossItems: 2,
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
export interface DropChance { id: string; chance: number }

export interface LootStage { id: string; levelRequired: number }

/** What one hunt will drop, decided before it starts: the kill and the monster that drop each item, and the boss's share. */
export interface LootPlan {
  /** The item is earned at that kill; the game shows it when the next monster of that kind falls. */
  drops: ({ kill: number; monster: string } & BagStack)[];
  boss: BagStack[];
}

/** Decides what the monsters and the boss of a stage drop. Putting it in the bag is PlayerItemsService.grantLoot. */
export class LootService {
  constructor(
    private readonly content: ContentService,
    private readonly lootTables: LootTableRepository,
    private readonly roll: Roll = randomRoll,
  ) {}

  /** Rolls what a hunt in this stage will drop, no piece above `best`. The game shows it; grantLoot decides what was earned. */
  async rollLoot(stage: LootStage, danger = 0, best: Rarity = "legendary"): Promise<LootPlan> {
    const catalog = await this.catalog();
    const { monsters, bossItems } = await this.stageLoot(catalog, stage, danger);
    const drops: LootPlan["drops"] = [];
    let kill = 0;
    for (let i = 0; i < LOOT_RULES.maxMonsterDrops; i++) {
      kill += between(this.roll, LOOT_RULES.killsPerDropMin, LOOT_RULES.killsPerDropMax);
      const monster = this.pick(monsters);
      const item = monster && this.pick(monster.items);
      if (item) drops.push({ kill, monster: monster.key, ...this.dropOf(catalog, item, lootLuck(danger, false), best) });
    }
    const boss: BagStack[] = [];
    for (let i = 0; i < LOOT_RULES.bossItems; i++) {
      const item = this.pick(bossItems);
      if (item) boss.push(this.dropOf(catalog, item, lootLuck(danger, true), best));
    }
    for (const id of this.stageMaterials(catalog, stage.id)) {
      boss.push({ id, qty: between(this.roll, LOOT_RULES.materialMin, LOOT_RULES.materialMax) });
    }
    const key = stageKey(catalog, stage, danger);
    if (key && this.roll(1000) < key.chance * 1000) boss.push({ id: key.id, qty: 1 });
    return { drops, boss };
  }

  /** Every item each monster of this stage can drop at normal danger, rarest first, with the same odds rollLoot uses. */
  async possibleLoot(stage: LootStage) {
    const catalog = await this.catalog();
    const { monsters, bossItems } = await this.stageLoot(catalog, stage, 0);
    const creatures = monsters.map((m) => ({ key: m.key, name: m.name, items: chances(m.items) }));
    // The odds of the whole stage: each monster's odds times how common it is.
    const all = new Map<string, number>();
    const total = sumWeights(monsters);
    monsters.forEach((m, i) => creatures[i]!.items.forEach(({ id, chance }) =>
      all.set(id, (all.get(id) ?? 0) + chance * m.weight / total)));
    return {
      monsters: {
        creatures,
        items: [...all].map(([id, chance]) => ({ id, chance })).sort((a, b) => a.chance - b.chance),
        killsPerDropMin: LOOT_RULES.killsPerDropMin,
        killsPerDropMax: LOOT_RULES.killsPerDropMax,
        maxDrops: LOOT_RULES.maxMonsterDrops,
        rarities: qualityOdds(lootLuck(0, false)),
      },
      boss: {
        items: chances(bossItems),
        count: LOOT_RULES.bossItems,
        materials: this.stageMaterials(catalog, stage.id),
        materialMin: LOOT_RULES.materialMin,
        materialMax: LOOT_RULES.materialMax,
        key: stageKey(catalog, stage, 0),
        rarities: qualityOdds(lootLuck(0, true)),
      },
    };
  }

  /** How many of the item fall and, for equipment, how good the piece is. */
  private dropOf(catalog: ItemCatalog, item: LootTableItem, luck: number, best: Rarity): BagStack {
    const quality = rollQuality(catalog[item.id], luck, this.roll, best);
    return { id: item.id, qty: between(this.roll, item.min, item.max), ...(quality && { quality }) };
  }

  /** The materials the boss of this stage always leaves. */
  private stageMaterials(catalog: ItemCatalog, stageId: string): string[] {
    return Object.entries(catalog)
      .filter(([, item]) => item.type === "material" && item.drops_in?.includes(stageId))
      .map(([id]) => id);
  }

  /** The stage's monsters with only the items its level lets fall; those with none are left out. */
  private async stageLoot(catalog: ItemCatalog, stage: LootStage, danger: number) {
    const creatures = await this.lootTables.forStage(stage.id);
    const monsters = creatures
      .filter((c) => !c.boss && c.quantity > 0)
      .map((c) => ({ key: c.key, name: c.name, weight: c.quantity, items: this.itemsFor(catalog, c, stage, danger) }))
      .filter((c) => c.items.length > 0);
    const boss = creatures.find((c) => c.boss);
    return { monsters, bossItems: boss ? this.itemsFor(catalog, boss, stage, danger) : [] };
  }

  private itemsFor(catalog: ItemCatalog, creature: StageCreature, stage: LootStage, danger: number): LootTableItem[] {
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

  /** One of these at random, the heavier the likelier; null when there are none. */
  private pick<T extends { weight: number }>(pool: T[]): T | null {
    if (pool.length === 0) return null;
    // Whole steps of 1/1000 keep the roll an integer.
    const point = this.roll(Math.round(sumWeights(pool) * 1000)) / 1000;
    return pool[indexAt(pool.map((entry) => entry.weight), point)]!;
  }

  private async catalog(): Promise<ItemCatalog> {
    return (await this.content.get()).items;
  }
}

/** The key of a chest the boss of this stage can leave, and its chance. */
function stageKey(catalog: ItemCatalog, stage: LootStage, danger: number): DropChance | null {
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

function sumWeights(pool: { weight: number }[]): number {
  return pool.reduce((sum, p) => sum + p.weight, 0);
}

function chances(pool: LootTableItem[]): DropChance[] {
  const total = sumWeights(pool);
  return pool.map(({ id, weight }) => ({ id, chance: weight / total })).sort((a, b) => a.chance - b.chance);
}
