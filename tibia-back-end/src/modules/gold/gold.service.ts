import { AppError } from "../../shared/errors.js";
import { gameDay, nextGameDay } from "../../shared/game-day.js";
import type { ContentService } from "../content/content.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { GoldReason, GoldRepository } from "./gold.repository.js";

/** How gold is earned and spent. The game only shows it; these numbers live here. */
export const GOLD_RULES = {
  /** For each monster the server counted in a finished run (like the old 1 gold per experience vial). */
  perKill: 1,
  /** Extra share per danger level of the run. */
  dangerShare: 0.25,
  /** The mission giver's prize, once per game day. */
  daily: 100,
  /** Most gold a character gets from selling to merchants in one game day. The bag still lives in the
   *  game, so the server can't see what is sold; this keeps an edited save from making endless gold. */
  npcSalesPerDay: 20_000,
  /** Most copies of one item in one merchant purchase or sale. */
  maxQuantity: 100,
} as const;

export interface GoldReward {
  gained: number;
  balance: number;
}

export class GoldService {
  constructor(
    private readonly gold: GoldRepository,
    private readonly players: PlayerService,
    private readonly content?: ContentService,
    private readonly clock: () => number = Date.now,
  ) {}

  balance(playerId: number) {
    return this.gold.balance(playerId);
  }

  /** The character's gold and what the daily prize and merchant sales allow today. */
  async wallet(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const now = this.clock();
    const day = gameDay(now);
    const sold = await this.gold.earnedSince(playerId, "npc_sale", this.dayStart(now));
    return {
      gold: await this.gold.balance(playerId),
      daily: { amount: GOLD_RULES.daily, available: !(await this.gold.has(playerId, "daily", day)), nextAt: nextGameDay(now).toISOString() },
      npcSalesLeft: Math.max(0, GOLD_RULES.npcSalesPerDay - sold),
    };
  }

  /** Gold for a finished run, from the kills the server already capped. */
  async rewardRun(playerId: number, kills: number, danger: number): Promise<GoldReward> {
    const amount = Math.max(0, Math.round(kills * GOLD_RULES.perKill * (1 + GOLD_RULES.dangerShare * danger)));
    if (amount === 0) return { gained: 0, balance: await this.gold.balance(playerId) };
    const change = await this.gold.grant(playerId, amount, "stage_run", null);
    return { gained: change.done ? amount : 0, balance: change.balance };
  }

  /** The mission giver's daily prize; once per game day. */
  async claimDaily(accountId: number, playerId: number): Promise<GoldReward> {
    await this.players.getOwned(accountId, playerId);
    const change = await this.gold.grant(playerId, GOLD_RULES.daily, "daily", gameDay(this.clock()));
    if (!change.done) throw new AppError("Today's prize was already claimed", 409, "DAILY_CLAIMED");
    return { gained: GOLD_RULES.daily, balance: change.balance };
  }

  /** Buys from a merchant at the item's price; the game puts the item in the bag once this answers. */
  async buyFromMerchant(accountId: number, playerId: number, merchant: string, itemKey: string, quantity: number) {
    await this.players.getOwned(accountId, playerId);
    const content = await this.requireContent();
    // An empty merchant is the town market, which sells what any merchant sells.
    const sellers = merchant ? [content.merchants[merchant]].filter(Boolean) : Object.values(content.merchants);
    const item = content.items[itemKey];
    if (!item || !sellers.some((m) => m.items.includes(itemKey))) throw new AppError("This merchant doesn't sell that", 404, "NOT_SOLD_HERE");
    this.checkQuantity(quantity);
    const cost = item.price * quantity;
    const change = await this.gold.spend(playerId, cost, "npc_buy", null);
    if (!change.done) throw new AppError(`This costs ${cost} gold`, 422, "NOT_ENOUGH_GOLD");
    return { itemKey, quantity, spent: cost, gold: change.balance };
  }

  /** Sells to a merchant at the item's sell price, up to the daily limit. The game takes the item out of the bag. */
  async sellToMerchant(accountId: number, playerId: number, itemKey: string, quantity: number) {
    await this.players.getOwned(accountId, playerId);
    const item = (await this.requireContent()).items[itemKey];
    if (!item || item.sell <= 0) throw new AppError("Merchants don't buy this", 404, "NOT_BOUGHT");
    this.checkQuantity(quantity);
    const value = item.sell * quantity;
    const sold = await this.gold.earnedSince(playerId, "npc_sale", this.dayStart(this.clock()));
    if (sold + value > GOLD_RULES.npcSalesPerDay) {
      throw new AppError(`Merchants pay at most ${GOLD_RULES.npcSalesPerDay} gold a day`, 422, "SALES_LIMIT");
    }
    const change = await this.gold.grant(playerId, value, "npc_sale", null);
    return { itemKey, quantity, earned: value, gold: change.balance };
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

  private checkQuantity(quantity: number) {
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > GOLD_RULES.maxQuantity) {
      throw new AppError("Invalid quantity", 422, "INVALID_QUANTITY");
    }
  }

  private dayStart(now: number) {
    return new Date(nextGameDay(now).getTime() - 86_400_000);
  }

  private async requireContent() {
    if (!this.content) throw new AppError("Content is not available", 503, "CONTENT_UNAVAILABLE");
    return this.content.get();
  }
}
