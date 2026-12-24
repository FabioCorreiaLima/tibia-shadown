import { randomInt } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { DustRepository } from "./dust.repository.js";
import { nextRarity } from "../inventory/item-quality.js";
import { FORGE_RULES } from "./forge-rules.js";
import type { ForgeRepository } from "./forge.repository.js";

export class ForgeService {
  constructor(
    private readonly forge: ForgeRepository,
    private readonly players: PlayerService,
    private readonly gold: GoldService,
    private readonly dust: DustRepository,
    private readonly content: ContentService,
    private readonly items: PlayerItemsService,
    /** Paying and raising the tier are one transaction: both happen or neither. */
    private readonly uow: UnitOfWork,
    /** Returns 0..99; replaced in tests. */
    private readonly roll: () => number = () => randomInt(100),
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number) {
    const [upgrades, dust] = await Promise.all([this.forge.list(playerId), this.dust.balance(playerId)]);
    return { rules: FORGE_RULES, upgrades, dust };
  }

  /** The tier of each forged item of a character, for other services (ownership already checked). */
  forged(playerId: number) {
    return this.forge.list(playerId);
  }

  /** Destroys an item of the bag for its dust. The item and the dust move together or not at all. */
  async dismantle(accountId: number, playerId: number, index: number, itemKey: string, quantity: number) {
    await this.players.getOwned(accountId, playerId);
    const each = (await this.content.get()).items[itemKey]?.dust ?? 0;
    if (each <= 0) throw new AppError("This item leaves no dust", 422, "NO_DUST");
    return this.uow.run(async () => {
      const { items } = await this.items.destroy(playerId, index, quantity, itemKey);
      const change = await this.dust.grant(playerId, each * quantity, "dismantle", null);
      return { itemKey, quantity, gained: each * quantity, dust: change.balance, items };
    });
  }

  /** One try at the next tier. */
  async tryUpgrade(accountId: number, playerId: number, itemKey: string) {
    const { tier } = await this.wornItem(accountId, playerId, itemKey);
    if (tier >= FORGE_RULES.maxTier) throw new AppError("This item is at the highest tier", 422, "MAX_TIER");
    const price = { gold: FORGE_RULES.costs[tier]!, dust: FORGE_RULES.dust[tier]! };
    return this.uow.run(async () => {
      const left = await this.pay(playerId, price, `${itemKey}:${tier + 1}`);
      const success = this.roll() < FORGE_RULES.chances[tier]!;
      if (success && !(await this.forge.raise(playerId, itemKey, tier))) throw changedMeanwhile();
      return { itemKey, success, tier: success ? tier + 1 : tier, spent: price.gold, spentDust: price.dust, ...left };
    });
  }

  /** Gives the worn piece of an item at the highest tier the next rarity. It always works and the tier stays. */
  async raiseRarity(accountId: number, playerId: number, itemKey: string) {
    const { tier, rarity: from } = await this.wornItem(accountId, playerId, itemKey);
    const rarity = nextRarity(from);
    if (!rarity) throw new AppError("This item is already legendary", 422, "MAX_RARITY");
    if (tier < FORGE_RULES.maxTier) throw new AppError("Forge the item to the highest tier first", 422, "TIER_TOO_LOW");
    const price = FORGE_RULES.rarityCosts[rarity];
    return this.uow.run(async () => {
      const left = await this.pay(playerId, price, `${itemKey}:${rarity}`);
      const done = await this.items.raiseWornRarity(playerId, itemKey, from, rarity);
      if (!done) throw changedMeanwhile();
      return { itemKey, rarity, quality: done.quality, items: done.items, spent: price.gold, spentDust: price.dust, ...left };
    });
  }

  /** The tier of the item and the rarity of the worn piece; throws unless the forge can work on it. */
  private async wornItem(accountId: number, playerId: number, itemKey: string) {
    await this.players.getOwned(accountId, playerId);
    const item = (await this.content.get()).items[itemKey];
    if (!item) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
    if (!item.attack && !item.defense && !item.armor) {
      throw new AppError("Only weapons and armor can be forged", 422, "NOT_FORGEABLE");
    }
    // The forge works on what the character wears, read from the gear kept on the server.
    const { equipment, wornQuality } = await this.items.load(playerId);
    const slot = Object.keys(equipment).find((s) => equipment[s] === itemKey);
    if (!slot) {
      throw new AppError("Wear the item to forge it", 422, "ITEM_NOT_WORN");
    }
    const tier = (await this.forge.list(playerId)).find((u) => u.itemKey === itemKey)?.tier ?? 0;
    return { tier, rarity: wornQuality?.[slot]?.rarity ?? "common" as const };
  }

  /** Takes the gold and the dust; the ledgers keep one entry per try, named by `what`. */
  private async pay(playerId: number, price: { gold: number; dust: number }, what: string) {
    const ref = `${what}:${Date.now()}:${randomInt(1_000_000)}`;
    const gold = await this.gold.spend(playerId, price.gold, "forge", ref, "This try");
    const dust = await this.dust.spend(playerId, price.dust, "forge", ref);
    if (!dust.done) throw new AppError(`This try costs ${price.dust} dust`, 422, "NOT_ENOUGH_DUST");
    return { gold, dust: dust.balance };
  }
}

/** Another try changed the item at the same moment: nothing is kept, so the gold and the dust stay. */
function changedMeanwhile() {
  return new AppError("The item changed while forging; try again", 409, "FORGE_CONFLICT");
}
