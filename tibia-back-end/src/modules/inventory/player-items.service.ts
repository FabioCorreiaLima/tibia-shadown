import { randomInt } from "node:crypto";
import type { Transaction } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { PlayerService } from "../players/player.service.js";
import {
  addItem, canFit, countOf, equip, itemsView, moveInBag, removeAt, removeItem, unequip, useAt,
  type BagStack, type ItemCatalog, type PlayerItems,
} from "./bag.js";
import type { PlayerItemsRepository } from "./player-items.repository.js";

/**
 * What a stage drops. Item levels follow the level of the stage, not of the
 * character: monsters drop items around it, and the boss drops better ones.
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
  monsterWeights: { common: 50, uncommon: 25, rare: 10, epic: 3, legendary: 0.6 } as Record<string, number>,
  bossWeights: { common: 10, uncommon: 25, rare: 25, epic: 15, legendary: 4 } as Record<string, number>,
  materialMin: 1,
  materialMax: 2,
} as const;

/** An item a stage can drop and the share of the drops that are it (0 to 1). */
export interface DropChance { id: string; chance: number }

export interface LootStage { id: string; levelRequired: number }

/** What one hunt will drop, decided before it starts: the kill that drops each item, and the boss's share. */
export interface LootPlan {
  drops: { kill: number; id: string; qty: number }[];
  boss: BagStack[];
}

/**
 * The bag and the gear live on the server. The game shows them and asks for
 * each change; every change is checked here with the game's own rules.
 */
export class PlayerItemsService {
  constructor(
    private readonly items: PlayerItemsRepository,
    private readonly players: PlayerService,
    private readonly content: ContentService,
    private readonly roll: (max: number) => number = (max) => randomInt(max),
  ) {}

  async view(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return itemsView(await this.items.load(playerId));
  }

  async equip(accountId: number, playerId: number, index: number) {
    const player = await this.players.getOwned(accountId, playerId);
    const catalog = await this.catalog();
    const { items } = await this.items.update(playerId, (it) =>
      equip(it, catalog, index, player.level, (player.vocationName ?? "").toLowerCase()));
    return itemsView(items);
  }

  async unequip(accountId: number, playerId: number, slot: string) {
    await this.players.getOwned(accountId, playerId);
    const { items } = await this.items.update(playerId, (it) => unequip(it, slot));
    return itemsView(items);
  }

  async move(accountId: number, playerId: number, from: number, to: number) {
    await this.players.getOwned(accountId, playerId);
    const { items } = await this.items.update(playerId, (it) => moveInBag(it, from, to));
    return itemsView(items);
  }

  async use(accountId: number, playerId: number, index: number) {
    await this.players.getOwned(accountId, playerId);
    const catalog = await this.catalog();
    const { items, result } = await this.items.update(playerId, (it) => useAt(it, catalog, index));
    return { used: result, effect: catalog[result]?.effect ?? "", items: itemsView(items) };
  }

  async discard(accountId: number, playerId: number, index: number, quantity: number) {
    await this.players.getOwned(accountId, playerId);
    const { items, result } = await this.items.update(playerId, (it) => removeAt(it, index, quantity));
    return { discarded: result, items: itemsView(items) };
  }

  // --- For other services (ownership already checked) -----------------------

  load(playerId: number) {
    return this.items.load(playerId);
  }

  /** Throws unless all of these fit in the bag now. */
  async assertFits(playerId: number, wanted: BagStack[]) {
    const catalog = await this.catalog();
    const items = await this.items.load(playerId);
    this.addAll(items, catalog, wanted);
  }

  /** Puts items in the bag; throws, changing nothing, if any doesn't fit. */
  async give(playerId: number, wanted: BagStack[], tx?: Transaction) {
    const catalog = await this.catalog();
    const { items } = await this.items.update(playerId, (it) => this.addAll(it, catalog, wanted), tx);
    return itemsView(items);
  }

  /** Takes items out of the bag; throws, changing nothing, if any is missing. */
  async take(playerId: number, wanted: BagStack[], tx?: Transaction) {
    const { items } = await this.items.update(playerId, (it) => {
      for (const { id, qty } of wanted) {
        if (!removeItem(it, id, qty)) throw new AppError(`Missing ${qty} ${id}`, 422, "ITEM_NOT_IN_BAG");
      }
    }, tx);
    return itemsView(items);
  }

  /** How many of each key the bag holds. */
  async counts(playerId: number, keys: string[]) {
    const items = await this.items.load(playerId);
    return Object.fromEntries(keys.map((k) => [k, countOf(items, k)]));
  }

  /** Rolls what a hunt in this stage will drop. The game shows it; grantLoot decides what was earned. */
  async rollLoot(stage: LootStage): Promise<LootPlan> {
    const catalog = await this.catalog();
    const level = Math.max(1, stage.levelRequired);
    const drops: LootPlan["drops"] = [];
    let kill = 0;
    for (let i = 0; i < LOOT_RULES.maxMonsterDrops; i++) {
      kill += LOOT_RULES.killsPerDropMin + this.roll(LOOT_RULES.killsPerDropMax - LOOT_RULES.killsPerDropMin + 1);
      const id = this.randomItem(catalog, level, LOOT_RULES.monsterLevels, LOOT_RULES.monsterWeights);
      if (id) drops.push({ kill, id, qty: 1 });
    }
    const boss: BagStack[] = [];
    for (let i = 0; i < LOOT_RULES.bossItems; i++) {
      const id = this.randomItem(catalog, level, LOOT_RULES.bossLevels, LOOT_RULES.bossWeights);
      if (id) boss.push({ id, qty: 1 });
    }
    for (const id of this.stageMaterials(catalog, stage.id)) {
      boss.push({ id, qty: LOOT_RULES.materialMin + this.roll(LOOT_RULES.materialMax - LOOT_RULES.materialMin + 1) });
    }
    return { drops, boss };
  }

  /** Every item this stage can drop, rarest first, with the same odds rollLoot uses. */
  async possibleLoot(stage: LootStage) {
    const catalog = await this.catalog();
    const level = Math.max(1, stage.levelRequired);
    const chances = (range: { below: number; above: number }, rarity: Record<string, number>): DropChance[] => {
      const pool = this.lootPool(catalog, level, range, rarity);
      const total = pool.reduce((sum, p) => sum + p.weight, 0);
      return pool.map(({ id, weight }) => ({ id, chance: weight / total })).sort((a, b) => a.chance - b.chance);
    };
    return {
      monsters: {
        items: chances(LOOT_RULES.monsterLevels, LOOT_RULES.monsterWeights),
        killsPerDropMin: LOOT_RULES.killsPerDropMin,
        killsPerDropMax: LOOT_RULES.killsPerDropMax,
        maxDrops: LOOT_RULES.maxMonsterDrops,
      },
      boss: {
        items: chances(LOOT_RULES.bossLevels, LOOT_RULES.bossWeights),
        count: LOOT_RULES.bossItems,
        materials: this.stageMaterials(catalog, stage.id),
        materialMin: LOOT_RULES.materialMin,
        materialMax: LOOT_RULES.materialMax,
      },
    };
  }

  /**
   * Puts in the bag what the hunt earned: the drops up to the kills the server
   * accepted, and the boss's share when the stage was cleared. What doesn't
   * fit is left behind.
   */
  async grantLoot(playerId: number, plan: LootPlan, kills: number, cleared: boolean) {
    const catalog = await this.catalog();
    const earned: BagStack[] = plan.drops.filter((d) => d.kill <= kills).map(({ id, qty }) => ({ id, qty }));
    if (cleared) earned.push(...plan.boss);
    const { items, result } = await this.items.update(playerId, (it) =>
      earned.filter((s) => addItem(it, catalog, s.id, s.qty)));
    return { loot: result, lootLost: earned.length - result.length, items: itemsView(items) };
  }

  /** The materials the boss of this stage always leaves. */
  private stageMaterials(catalog: ItemCatalog, stageId: string): string[] {
    return Object.entries(catalog)
      .filter(([, item]) => item.type === "material" && item.drops_in?.includes(stageId))
      .map(([id]) => id);
  }

  /** The items around the level of a stage and how much each one weighs in a roll. */
  private lootPool(
    catalog: ItemCatalog, stageLevel: number, range: { below: number; above: number }, rarity: Record<string, number>,
  ): { id: string; weight: number }[] {
    const droppable = Object.entries(catalog).filter(([, item]) =>
      item.type !== "backpack" && item.type !== "material" && (item.level || 1) <= stageLevel + range.above);
    const near = droppable.filter(([, item]) => (item.level || 1) >= stageLevel - range.below);
    // Few items around this level (or none): take whatever is below it.
    const pool = near.length > 0 ? near : droppable;
    return pool.map(([id, item]) => ({ id, weight: rarity[item.rarity] ?? 1 }));
  }

  private randomItem(
    catalog: ItemCatalog, stageLevel: number, range: { below: number; above: number }, rarity: Record<string, number>,
  ): string | null {
    const pool = this.lootPool(catalog, stageLevel, range, rarity);
    const total = pool.reduce((sum, p) => sum + p.weight, 0);
    if (pool.length === 0 || total <= 0) return null;
    // Whole steps of 1/1000 keep the roll an integer.
    let pick = this.roll(Math.round(total * 1000)) / 1000;
    for (const { id, weight } of pool) {
      pick -= weight;
      if (pick < 0) return id;
    }
    return pool[pool.length - 1]!.id;
  }

  private addAll(items: PlayerItems, catalog: ItemCatalog, wanted: BagStack[]) {
    for (const { id, qty } of wanted) {
      if (!catalog[id]) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
      if (!canFit(items, catalog, id, qty) || !addItem(items, catalog, id, qty)) {
        throw new AppError("The bag is full", 422, "BAG_FULL");
      }
    }
  }

  private async catalog(): Promise<ItemCatalog> {
    return (await this.content.get()).items;
  }
}
