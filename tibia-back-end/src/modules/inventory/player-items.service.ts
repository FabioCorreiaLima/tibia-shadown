import { randomRoll, type Roll } from "../../shared/chance.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { PlayerService } from "../players/player.service.js";
import {
  addItem, countOf, itemsView, lockAt, moveInBag, plainestAt, removeAt, removeItem, useAt,
  type BagStack, type ItemCatalog, type PlayerItems,
} from "./bag.js";
import { equip, lockWorn, unequip } from "./worn-gear.js";
import { qualityOf } from "./item-quality.js";
import type { LootPlan } from "./loot.service.js";
import type { WearRepository } from "../wear/wear.repository.js";
import type { PlayerItemsRepository } from "./player-items.repository.js";

/**
 * The bag and the gear live on the server. The game shows them and asks for
 * each change; every change is checked here with the game's own rules.
 */
export class PlayerItemsService {
  constructor(
    private readonly items: PlayerItemsRepository,
    private readonly players: PlayerService,
    private readonly content: ContentService,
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

  /**
   * Puts in the bag what the hunt earned: the drops up to the kills the server
   * accepted, and the boss's share when the stage was cleared. What doesn't
   * fit is left behind, and what `refuses` turns away comes back in `refused`.
   */
  async grantLoot(playerId: number, plan: LootPlan, { kills, cleared, fortune = 0 }: { kills: number; cleared: boolean; fortune?: number },
      refuses: (stack: BagStack) => boolean = () => false) {
    const catalog = await this.catalog();
    const earned: BagStack[] = plan.drops.filter((d) => d.kill <= kills && (d.fortune ?? 0) <= fortune)
     .map(({ id, qty, quality }) => ({ id, qty, ...(quality && { quality }) }));
    if (cleared) earned.push(...plan.boss);
    const refused = earned.filter(refuses);
    const wanted = earned.filter((s) => !refused.includes(s));
    const { items, result } = await this.items.update(playerId, (it) =>
      wanted.filter((s) => addItem(it, catalog, s.id, s.qty, s.quality)));
    return { loot: result, lootLost: wanted.length - result.length, refused, items: itemsView(items) };
  }

  private addAll(items: PlayerItems, catalog: ItemCatalog, wanted: BagStack[]) {
    for (const { id, qty, quality } of wanted) {
      if (!catalog[id]) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
      if (!addItem(items, catalog, id, qty, quality)) {
        throw new AppError("The bag is full", 422, "BAG_FULL");
      }
    }
  }

  private async catalog(): Promise<ItemCatalog> {
    return (await this.content.get()).items;
  }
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
