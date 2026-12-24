import { between, indexAt, randomRoll, type Roll } from "../../shared/chance.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import { CHEST_RULES, keyOfStage } from "../chests/chest-rules.js";
import { EXPERIENCE_RULES } from "../stages/run-experience.js";
import type { PlayerService } from "../players/player.service.js";
import {
  addItem, canFit, countOf, EQUIPMENT_COLUMNS, equip, itemsView, lockAt, lockWorn, moveInBag, plainestAt, removeAt, removeItem, unequip, useAt,
  type BagStack, type ItemCatalog, type PlayerItems,
} from "./bag.js";
import { lootLuck, qualityOdds, qualityOf, rarityRank, rollQuality, type Rarity } from "./item-quality.js";
import type { LootTableItem, LootTableRepository, StageCreature } from "./loot-table.repository.js";
import type { WearRepository } from "../wear/wear.repository.js";
import type { PlayerItemsRepository } from "./player-items.repository.js";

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

/**
 * The bag and the gear live on the server. The game shows them and asks for
 * each change; every change is checked here with the game's own rules.
 */
export class PlayerItemsService {
  constructor(
    private readonly items: PlayerItemsRepository,
    private readonly players: PlayerService,
    private readonly content: ContentService,
    private readonly lootTables: LootTableRepository,
    private readonly wear: WearRepository,
    private readonly roll: Roll = randomRoll,
  ) {}

  async view(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.viewOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async viewOf(playerId: number) {
    return itemsView(await this.items.load(playerId));
  }

  async equip(accountId: number, playerId: number, index: number) {
    const player = await this.players.getOwned(accountId, playerId);
    const catalog = await this.catalog();
    const broken = await this.broken(playerId);
    const { items } = await this.items.update(playerId, (it) => {
      if (broken.has(it.bag[index]?.id ?? "")) throw new AppError("Repair the item first", 422, "ITEM_BROKEN");
      equip(it, catalog, index, player.level, (player.vocationName ?? "").toLowerCase());
    });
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

  async discard(accountId: number, playerId: number, index: number, quantity: number, expected?: string) {
    await this.players.getOwned(accountId, playerId);
    const { items, result } = await this.destroy(playerId, index, quantity, expected);
    return { discarded: result, items };
  }

  /** Locks or frees an item, in the bag or worn. */
  async lock(accountId: number, playerId: number, where: { index: number } | { slot: string }, locked: boolean) {
    await this.players.getOwned(accountId, playerId);
    const { items } = await this.items.update(playerId, (it) =>
      "slot" in where ? lockWorn(it, where.slot, locked) : lockAt(it, where.index, locked));
    return itemsView(items);
  }

  // --- For other services (ownership already checked) -----------------------

  load(playerId: number) {
    return this.items.load(playerId);
  }

  /** The items with no uses left: they give nothing and can't be put on until repaired. */
  async broken(playerId: number) {
    return new Set((await this.wear.list(playerId)).filter((w) => w.usesLeft <= 0).map((w) => w.itemKey));
  }

  /**
   * Takes an item out of the bag for good and records it. With `expected`, only
   * if that is the item there: the bag may have changed since the player looked.
   */
  async destroy(playerId: number, index: number, quantity: number, expected?: string) {
    const catalog = await this.catalog();
    const { items, result } = await this.items.destroy(playerId, (it) => {
      if (expected !== undefined) assertThere(it, index, expected);
      return removeAt(it, index, quantity);
    }, (key) => catalog[key]?.name ?? key);
    return { items: itemsView(items), result };
  }

  /** Throws unless all of these fit in the bag now. */
  async assertFits(playerId: number, wanted: BagStack[]) {
    const catalog = await this.catalog();
    const items = await this.items.load(playerId);
    this.addAll(items, catalog, wanted);
  }

  /** Puts items in the bag; throws, changing nothing, if any doesn't fit. */
  async give(playerId: number, wanted: BagStack[]) {
    const catalog = await this.catalog();
    const { items } = await this.items.update(playerId, (it) => this.addAll(it, catalog, wanted));
    return itemsView(items);
  }

  /**
   * Takes out of the bag what the character sells. One piece leaves with what
   * makes it better: the one at `index`, or the most ordinary when no place is
   * named. Throws, changing nothing, if it isn't there or is locked.
   */
  async takeForSale(playerId: number, id: string, qty: number, index?: number) {
    const { items, result } = await this.items.update(playerId, (it) => {
      if (index !== undefined && qty === 1) assertThere(it, index, id);
      const place = index ?? plainestAt(it, id);
      if (qty === 1 && place >= 0) return removeAt(it, place, 1);
      takeAll(it, [{ id, qty }]);
      return undefined;
    });
    return { items: itemsView(items), piece: result };
  }

  /** Gives the worn item its next rarity, with a new bonus; null, changing nothing, when it isn't worn or isn't of rarity `from` anymore. */
  async raiseWornRarity(playerId: number, itemKey: string, from: string, to: string) {
    const item = (await this.catalog())[itemKey];
    const { items, result } = await this.items.update(playerId, (it) => {
      const slot = Object.keys(it.equipment).find((s) => it.equipment[s] === itemKey);
      const before = slot ? it.wornQuality?.[slot] : undefined;
      if (!item || !slot || (before?.rarity ?? "common") !== from) return null;
      const quality = qualityOf(item, to, this.roll, before)!;
      it.wornQuality = { ...it.wornQuality, [slot]: quality };
      return quality;
    });
    return result && { quality: result, items: itemsView(items) };
  }

  /** Takes items out of the bag; throws, changing nothing, if any is missing. */
  async take(playerId: number, wanted: BagStack[]) {
    const { items } = await this.items.update(playerId, (it) => takeAll(it, wanted));
    return itemsView(items);
  }

  /** How many of each key the bag holds. */
  async counts(playerId: number, keys: string[]) {
    const items = await this.items.load(playerId);
    return Object.fromEntries(keys.map((k) => [k, countOf(items, k)]));
  }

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

  /**
   * Puts in the bag what the hunt earned: the drops up to the kills the server
   * accepted, and the boss's share when the stage was cleared. What doesn't
   * fit is left behind.
   */
  async grantLoot(playerId: number, plan: LootPlan, kills: number, cleared: boolean) {
    const catalog = await this.catalog();
    const earned: BagStack[] = plan.drops.filter((d) => d.kill <= kills).map(({ id, qty, quality }) => ({ id, qty, ...(quality && { quality }) }));
    if (cleared) earned.push(...plan.boss);
    const { items, result } = await this.items.update(playerId, (it) =>
      earned.filter((s) => addItem(it, catalog, s.id, s.qty, s.quality)));
    return { loot: result, lootLost: earned.length - result.length, items: itemsView(items) };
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

  private addAll(items: PlayerItems, catalog: ItemCatalog, wanted: BagStack[]) {
    for (const { id, qty, quality } of wanted) {
      if (!catalog[id]) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
      if (!canFit(items, catalog, id, qty) || !addItem(items, catalog, id, qty, quality)) {
        throw new AppError("The bag is full", 422, "BAG_FULL");
      }
    }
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

/** Takes these out of the bag; throws at the first one missing. */
function takeAll(items: PlayerItems, wanted: BagStack[]) {
  for (const { id, qty } of wanted) {
    if (removeItem(items, id, qty)) continue;
    if (countOf(items, id) >= qty) throw new AppError(`${id} is locked`, 422, "ITEM_LOCKED");
    throw new AppError(`Missing ${qty} ${id}`, 422, "ITEM_NOT_IN_BAG");
  }
}

/** The bag may have changed since the player looked. */
function assertThere(items: PlayerItems, index: number, expected: string) {
  if (items.bag[index]?.id !== expected) throw new AppError("The bag changed", 409, "ITEM_NOT_IN_BAG");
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
