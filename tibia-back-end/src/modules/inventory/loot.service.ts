import { between, indexAt, randomRoll, type Roll } from "../../shared/chance.js";
import type { ContentService } from "../content/content.service.js";
import type { BagStack, ItemCatalog } from "./bag.js";
import { lootLuck, qualityOdds, rollQuality, type Rarity } from "./item-quality.js";
import { chances, itemsFor, LOOT_RULES, stageKey, stageMaterials, sumWeights, type LootStage } from "./loot-odds.js";
import type { LootTableItem, LootTableRepository } from "./loot-table.repository.js";

/** `fortune`: only a character with this much luck gets it (LOOT_RULES.fortune). */
type PlannedDrop = { kill: number; monster: string; fortune?: number } & BagStack;

/** What one hunt will drop, decided before it starts: the kill and the monster that drop each item, and the boss's share. */
export interface LootPlan {
  /** The item is earned at that kill; the game shows it when the next monster of that kind falls. */
  drops: PlannedDrop[];
  boss: BagStack[];
}

interface MonsterLoot { key: string; name: string; weight: number; items: LootTableItem[] }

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
    for (const id of stageMaterials(catalog, stage.id)) {
      boss.push({ id, qty: between(this.roll, LOOT_RULES.materialMin, LOOT_RULES.materialMax) });
    }
    const key = stageKey(catalog, stage, danger);
    if (key && this.roll(1000) < key.chance * 1000) boss.push({ id: key.id, qty: 1 });
    return { drops: this.withLuckyDrops(catalog, monsters, drops, lootLuck(danger, false), best), boss };
  }

  /** The drops, some of them followed by a second item for who has luck enough. */
  private withLuckyDrops(catalog: ItemCatalog, monsters: MonsterLoot[], drops: PlannedDrop[], luck: number, best: Rarity): PlannedDrop[] {
    const { steps, chancePerStep } = LOOT_RULES.fortune;
    return drops.flatMap((drop) => {
      const { kill, monster } = drop;
      const fortune = Math.floor(this.roll(100) / chancePerStep) + 1;
      const item = fortune <= steps && this.pick(monsters.find((m) => m.key === monster)!.items);
      return item ? [drop, { kill, monster, fortune, ...this.dropOf(catalog, item, luck, best) }] : [drop];
    });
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
        materials: stageMaterials(catalog, stage.id),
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

  /** The stage's monsters with only the items its level lets fall; those with none are left out. */
  private async stageLoot(catalog: ItemCatalog, stage: LootStage, danger: number): Promise<{ monsters: MonsterLoot[]; bossItems: LootTableItem[] }> {
    const creatures = await this.lootTables.forStage(stage.id);
    const monsters = creatures
      .filter((c) => !c.boss && c.quantity > 0)
      .map((c) => ({ key: c.key, name: c.name, weight: c.quantity, items: itemsFor(catalog, c, stage, danger) }))
      .filter((c) => c.items.length > 0);
    const boss = creatures.find((c) => c.boss);
    return { monsters, bossItems: boss ? itemsFor(catalog, boss, stage, danger) : [] };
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
