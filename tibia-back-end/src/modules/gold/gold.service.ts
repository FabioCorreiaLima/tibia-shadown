import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import { gameDay, nextGameDay } from "../../shared/game-day.js";
import type { ContentService } from "../content/content.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { GoldReason, GoldRepository } from "./gold.repository.js";

/** How gold is earned and spent. The game only shows it; these numbers live here. */
export const GOLD_RULES = {
  /** For each monster the server counted in a finished run (like the old 1 gold per experience vial). */
  perKill: 1,
  /** Extra share per danger level of the run. */
  dangerShare: 0.25,
  /** The mission giver's prize, once per game day. */
  daily: 100,
  /** Most copies of one item in one merchant purchase or sale. */
  maxQuantity: 100,
  /** A new character's first gold (the game gave the same 300 before gold moved to the server). */
  starter: 300,
} as const;

export interface GoldReward {
  gained: number;
  balance: number;
}

export class GoldService {
  constructor(
    private readonly gold: GoldRepository,
    private readonly players: PlayerService,
    private readonly content: ContentService,
    private readonly items: PlayerItemsService,
    /** Buying and selling with a merchant move gold and the bag in one transaction. */
    private readonly uow: UnitOfWork,
    private readonly clock: () => number = Date.now,
  ) {}

  balance(playerId: number) {
    return this.gold.balance(playerId);
  }

  /** The character's gold and whether today's prize is still there. */
  async wallet(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const now = this.clock();
    const day = gameDay(now);
    return {
      gold: await this.gold.balance(playerId),
      daily: { amount: GOLD_RULES.daily, available: !(await this.gold.has(playerId, "daily", day)), nextAt: nextGameDay(now).toISOString() },
    };
  }

  /** Gold for a finished run, from the kills the server already capped. */
  async rewardRun(playerId: number, runId: string, kills: number, danger: number): Promise<GoldReward> {
    const amount = Math.max(0, Math.round(kills * GOLD_RULES.perKill * (1 + GOLD_RULES.dangerShare * danger)));
    if (amount === 0) return { gained: 0, balance: await this.gold.balance(playerId) };
    const change = await this.gold.grant(playerId, amount, "stage_run", `run:${runId}`);
    return { gained: change.done ? amount : 0, balance: change.balance };
  }

  /** The mission giver's daily prize; once per game day. */
  async claimDaily(accountId: number, playerId: number): Promise<GoldReward> {
    await this.players.getOwned(accountId, playerId);
    const change = await this.gold.grant(playerId, GOLD_RULES.daily, "daily", gameDay(this.clock()));
    if (!change.done) throw new AppError("Today's prize was already claimed", 409, "DAILY_CLAIMED");
    return { gained: GOLD_RULES.daily, balance: change.balance };
  }

  /** Buys from a merchant at the item's price; the item goes into the bag kept on the server. */
  async buyFromMerchant(accountId: number, playerId: number, merchant: string, itemKey: string, quantity: number) {
    await this.players.getOwned(accountId, playerId);
    const content = await this.content.get();
    // An empty merchant is the town market, which sells what any merchant sells.
    const sellers = merchant ? [content.merchants[merchant]].filter(Boolean) : Object.values(content.merchants);
    const item = content.items[itemKey];
    if (!item || !sellers.some((m) => m.items.includes(itemKey))) throw new AppError("This merchant doesn't sell that", 404, "NOT_SOLD_HERE");
    this.checkQuantity(quantity);
    const wanted = [{ id: itemKey, qty: quantity }];
    await this.items.assertFits(playerId, wanted);
    const cost = item.price * quantity;
    // Paying and delivering are one transaction: if the bag fails, the gold stays.
    return this.uow.run(async () => {
      const change = await this.gold.spend(playerId, cost, "npc_buy", null);
      if (!change.done) throw new AppError(`This costs ${cost} gold`, 422, "NOT_ENOUGH_GOLD");
      const items = await this.items.give(playerId, wanted);
      return { itemKey, quantity, spent: cost, gold: change.balance, items };
    });
  }

  /** Sells to a merchant at the item's sell price; the item leaves the bag kept on the server first. With `index`, the one at that place of the bag. */
  async sellToMerchant(accountId: number, playerId: number, itemKey: string, quantity: number, index?: number) {
    await this.players.getOwned(accountId, playerId);
    const item = (await this.content.get()).items[itemKey];
    if (!item || item.sell <= 0) throw new AppError("Merchants don't buy this", 404, "NOT_BOUGHT");
    this.checkQuantity(quantity);
    const value = item.sell * quantity;
    // Taking the item and paying are one transaction: if the payment fails, the item stays in the bag.
    return this.uow.run(async () => {
      const items = index !== undefined && quantity === 1
        ? (await this.items.takePiece(playerId, index, itemKey)).items
        : await this.items.take(playerId, [{ id: itemKey, qty: quantity }]);
      const change = await this.gold.grant(playerId, value, "npc_sale", null);
      return { itemKey, quantity, earned: value, gold: change.balance, items };
    });
  }

  /** Takes gold for something the server sells (forge, enchantment, guild); throws when there isn't enough. */
  async spend(playerId: number, amount: number, reason: GoldReason, ref: string | null, what = "This") {
    const change = await this.gold.spend(playerId, amount, reason, ref);
    if (!change.done) throw new AppError(`${what} costs ${amount} gold`, 422, "NOT_ENOUGH_GOLD");
    return change.balance;
  }

  /** Gives gold back or pays a seller; `ref` keeps it to once. */
  async grant(playerId: number, amount: number, reason: GoldReason, ref: string | null) {
    return (await this.gold.grant(playerId, amount, reason, ref)).balance;
  }

  /** Whether this gold was already given or taken. */
  wasPaid(playerId: number, reason: GoldReason, ref: string) {
    return this.gold.has(playerId, reason, ref);
  }

  /** How many times this gold was given or taken with a ref that begins like this. */
  timesPaid(playerId: number, reason: GoldReason, refPrefix: string) {
    return this.gold.count(playerId, reason, refPrefix);
  }

  private checkQuantity(quantity: number) {
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > GOLD_RULES.maxQuantity) {
      throw new AppError("Invalid quantity", 422, "INVALID_QUANTITY");
    }
  }
}
