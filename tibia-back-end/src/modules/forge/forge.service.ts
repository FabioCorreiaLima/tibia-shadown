import { randomInt } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { DustRepository } from "./dust.repository.js";
import type { ForgeRepository } from "./forge.repository.js";

/** The forge's numbers. The game only shows them; the server decides each try. */
export const FORGE_RULES = {
  maxTier: 5,
  /** Gold to try the next tier; index 0 is the try from +0 to +1. */
  costs: [300, 600, 1200, 2000, 3000],
  /** Dust for each try, from dismantled items (home_item.dust). */
  dust: [20, 50, 100, 200, 400],
  /** Chance in percent that the try works; a failed try keeps the tier and the gold and the dust are spent. */
  chances: [100, 85, 70, 55, 40],
  /** Each tier adds this share of the item's attack, defense and armor (at least 1). */
  bonusPerTier: 0.1,
} as const;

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
    const upgrades = await this.forge.list(playerId);
    return { rules: FORGE_RULES, upgrades, dust: await this.dust.balance(playerId) };
  }

  /** Tiers of a character's forged items, for other services (ownership already checked). */
  tiers(playerId: number) {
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

  async tryUpgrade(accountId: number, playerId: number, itemKey: string) {
    await this.players.getOwned(accountId, playerId);
    const item = (await this.content.get()).items[itemKey];
    if (!item) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
    if (!item.attack && !item.defense && !item.armor) {
      throw new AppError("Only weapons and armor can be forged", 422, "NOT_FORGEABLE");
    }
    // The forge works on what the character wears, read from the gear kept on the server.
    if (!Object.values((await this.items.load(playerId)).equipment).includes(itemKey)) {
      throw new AppError("Wear the item to forge it", 422, "ITEM_NOT_WORN");
    }
    const tier = (await this.forge.list(playerId)).find((u) => u.itemKey === itemKey)?.tier ?? 0;
    if (tier >= FORGE_RULES.maxTier) throw new AppError("This item is at the highest tier", 422, "MAX_TIER");
    const cost = FORGE_RULES.costs[tier];
    // The gold ledger keeps one entry per try; the ref names the item and the tier tried.
    const ref = `${itemKey}:${tier + 1}:${Date.now()}:${randomInt(1_000_000)}`;
    return this.uow.run(async () => {
      const balance = await this.gold.spend(playerId, cost, "forge", ref, "This try");
      const dust = await this.dust.spend(playerId, FORGE_RULES.dust[tier], "forge", ref);
      if (!dust.done) throw new AppError(`This try costs ${FORGE_RULES.dust[tier]} dust`, 422, "NOT_ENOUGH_DUST");
      const success = this.roll() < FORGE_RULES.chances[tier];
      if (success && !(await this.forge.raise(playerId, itemKey, tier))) {
        // Another try changed the item at the same moment: nothing is kept, so the gold and the dust stay.
        throw new AppError("The item changed while forging; try again", 409, "FORGE_CONFLICT");
      }
      return { itemKey, success, tier: success ? tier + 1 : tier, spent: cost, gold: balance, spentDust: FORGE_RULES.dust[tier], dust: dust.balance };
    });
  }
}
