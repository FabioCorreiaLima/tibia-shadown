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

/** Loot after a won hunt: how many random items, and how rare they come. */
export const LOOT_RULES = {
  itemsPerClear: 2,
  levelsAbove: 5,
  weights: { common: 50, uncommon: 25, rare: 10, epic: 3, legendary: 0.6 } as Record<string, number>,
  materialMin: 1,
  materialMax: 2,
} as const;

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

  /**
   * Loot for a won hunt, rolled here: a few random items up to a little above
   * the character's level, and each of this stage's materials. What doesn't fit
   * is left behind, as it was in the game.
   */
  async grantLoot(playerId: number, stageId: string, level: number) {
    const catalog = await this.catalog();
    const rolled: BagStack[] = [];
    for (let i = 0; i < LOOT_RULES.itemsPerClear; i++) {
      const key = this.randomItem(catalog, level + LOOT_RULES.levelsAbove);
      if (key) rolled.push({ id: key, qty: 1 });
    }
    for (const [key, item] of Object.entries(catalog)) {
      if (item.type === "material" && item.drops_in?.includes(stageId)) {
        rolled.push({ id: key, qty: LOOT_RULES.materialMin + this.roll(LOOT_RULES.materialMax - LOOT_RULES.materialMin + 1) });
      }
    }
    const { items, result } = await this.items.update(playerId, (it) =>
      rolled.filter((s) => addItem(it, catalog, s.id, s.qty)));
    return { loot: result, items: itemsView(items) };
  }

  private randomItem(catalog: ItemCatalog, maxLevel: number): string | null {
    const pool = Object.entries(catalog).filter(([, item]) =>
      (item.level || 1) <= maxLevel && item.type !== "backpack" && item.type !== "material");
    const weights = pool.map(([, item]) => LOOT_RULES.weights[item.rarity] ?? 1);
    const total = weights.reduce((a, b) => a + b, 0);
    if (pool.length === 0 || total <= 0) return null;
    // Whole steps of 1/1000 keep the roll an integer.
    let pick = this.roll(Math.round(total * 1000)) / 1000;
    for (let i = 0; i < pool.length; i++) {
      pick -= weights[i]!;
      if (pick < 0) return pool[i]![0];
    }
    return pool[pool.length - 1]![0];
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
