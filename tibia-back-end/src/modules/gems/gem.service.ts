import type { Transaction } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { GemRepository } from "./gem.repository.js";

/** How gems are earned and spent. The game only shows them; these numbers live here. */
export const GEM_RULES = {
  /** Given once to every character, the first time its gems are read. */
  welcome: 30,
  /** For each cleared stage run. */
  stageClear: 5,
  /** Extra, the first time a character clears a stage. */
  firstClear: 20,
  /** Cost of getting back up after falling in a stage; once per run. */
  revive: 15,
} as const;

export interface GemReward {
  gained: number;
  balance: number;
}

export class GemService {
  constructor(
    private readonly gems: GemRepository,
    private readonly players: PlayerService,
  ) {}

  /** The character's gems and what a revive costs. */
  async wallet(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const balance = await this.balanceWithWelcome(playerId);
    return { gems: balance, reviveCost: GEM_RULES.revive };
  }

  /** Gems for a finished run; `firstClear` is true when this run was the character's first clear of the stage. */
  async rewardRun(playerId: number, stageId: string, cleared: boolean, firstClear: boolean, dangerBonus = 0): Promise<GemReward> {
    let balance = await this.balanceWithWelcome(playerId);
    let gained = 0;
    if (cleared) {
      // A higher danger level pays a little more for the same clear.
      const amount = GEM_RULES.stageClear + Math.max(0, Math.floor(dangerBonus));
      const clear = await this.gems.grant(playerId, amount, "stage_clear", null);
      if (clear.done) gained += amount;
      balance = clear.balance;
      if (firstClear) {
        const first = await this.gems.grant(playerId, GEM_RULES.firstClear, "first_clear", stageId);
        if (first.done) gained += GEM_RULES.firstClear;
        balance = first.balance;
      }
    }
    return { gained, balance };
  }

  /** Gems for helping win a world invasion; `ref` names the invasion, so each pays once. */
  async rewardRaid(playerId: number, ref: string, amount: number): Promise<GemReward> {
    await this.balanceWithWelcome(playerId);
    const change = await this.gems.grant(playerId, amount, "raid", ref);
    return { gained: change.done ? amount : 0, balance: change.balance };
  }

  /** Gems for a finished daily task; `ref` names the day and task, so each is paid once. */
  async rewardDailyTask(playerId: number, ref: string, amount: number): Promise<GemReward> {
    await this.balanceWithWelcome(playerId);
    const change = await this.gems.grant(playerId, amount, "daily_task", ref);
    return { gained: change.done ? amount : 0, balance: change.balance };
  }

  /** Pays the bonus for today's boss; the day is the ref, so it pays once a day. */
  async rewardDailyBoss(playerId: number, day: string, amount: number): Promise<GemReward> {
    await this.balanceWithWelcome(playerId);
    const change = await this.gems.grant(playerId, amount, "daily_boss", day);
    return { gained: change.done ? amount : 0, balance: change.balance };
  }

  /** Whether today's boss bonus was already paid. */
  dailyBossPaid(playerId: number, day: string) {
    return this.gems.has(playerId, "daily_boss", day);
  }

  /** Takes the gems of a forge try; `ref` is unique for each try. */
  async spendForge(playerId: number, amount: number, ref: string) {
    await this.balanceWithWelcome(playerId);
    const change = await this.gems.spend(playerId, amount, "forge", ref);
    if (!change.done) throw new AppError(`This forge try costs ${amount} gems`, 422, "NOT_ENOUGH_GEMS");
    return { balance: change.balance, ref };
  }

  /** Takes the gems of an enchantment; returns the new balance. */
  async spendEnchantment(playerId: number, amount: number, ref: string) {
    await this.balanceWithWelcome(playerId);
    const change = await this.gems.spend(playerId, amount, "enchantment", ref);
    if (change.repeated) throw new AppError("This enchantment was just paid", 409, "ENCHANTMENT_REPEATED");
    if (!change.done) throw new AppError(`This enchantment costs ${amount} gems`, 422, "NOT_ENOUGH_GEMS");
    return change.balance;
  }

  /**
   * Takes the price of an outfit. `ref` names the outfit, so each one is paid
   * once: `repeated` is true when it was already paid before.
   */
  async spendOutfit(playerId: number, amount: number, ref: string) {
    await this.balanceWithWelcome(playerId);
    const change = await this.gems.spend(playerId, amount, "outfit", ref);
    if (!change.done && !change.repeated) throw new AppError(`This outfit costs ${amount} gems`, 422, "NOT_ENOUGH_GEMS");
    return { balance: change.balance, repeated: change.repeated };
  }

  /** Takes the gems to found a guild; `ref` is unique for each try. */
  async spendGuild(playerId: number, amount: number, ref: string, tx?: Transaction) {
    if (!tx) await this.balanceWithWelcome(playerId);
    const change = await this.gems.spend(playerId, amount, "guild_create", ref, tx);
    if (!change.done) throw new AppError(`Founding a guild costs ${amount} gems`, 422, "NOT_ENOUGH_GEMS");
    return change.balance;
  }

  /** Gives back the gems of a guild that could not be founded. */
  async refundGuild(playerId: number, amount: number, ref: string) {
    return (await this.gems.grant(playerId, amount, "guild_refund", ref)).balance;
  }

  /** Takes the price of a market offer; `ref` is the offer, so it is paid only once. Returns the new balance. */
  /**
   * Gives the welcome gems if they were never given. Call it before a market
   * transaction for both sides, so the transaction itself only moves the price.
   */
  async ensureWelcome(playerId: number) {
    await this.balanceWithWelcome(playerId);
  }

  async spendMarket(playerId: number, amount: number, ref: string, tx?: Transaction) {
    if (!tx) await this.balanceWithWelcome(playerId);
    const change = await this.gems.spend(playerId, amount, "market_buy", ref, tx);
    if (change.repeated) throw new AppError("This offer is no longer on sale", 409, "LISTING_GONE");
    if (!change.done) throw new AppError(`This offer costs ${amount} gems`, 422, "NOT_ENOUGH_GEMS");
    return change.balance;
  }

  /** Pays the seller of a market offer. */
  async payMarketSale(playerId: number, amount: number, ref: string, tx?: Transaction) {
    if (amount <= 0) return;
    if (!tx) await this.balanceWithWelcome(playerId);
    await this.gems.grant(playerId, amount, "market_sale", ref, tx);
  }

  /** Gives back the gems of a forge try that could not be saved. */
  async refundForge(playerId: number, amount: number, ref: string) {
    const change = await this.gems.grant(playerId, amount, "forge_refund", ref);
    return change.balance;
  }

  /** Takes the revive cost; `runRef` names the run so it can be used only once there. */
  async spendRevive(playerId: number, runRef: string) {
    await this.balanceWithWelcome(playerId);
    const change = await this.gems.spend(playerId, GEM_RULES.revive, "revive", runRef);
    if (change.repeated) throw new AppError("Already revived in this run", 409, "REVIVE_USED");
    if (!change.done) throw new AppError(`A revive costs ${GEM_RULES.revive} gems`, 422, "NOT_ENOUGH_GEMS");
    return { gems: change.balance, spent: GEM_RULES.revive };
  }

  /** The character's gems (with the welcome gems, the first time). */
  balanceOf(playerId: number) {
    return this.balanceWithWelcome(playerId);
  }

  private async balanceWithWelcome(playerId: number) {
    const welcome = await this.gems.grant(playerId, GEM_RULES.welcome, "welcome", "welcome");
    return welcome.balance;
  }
}
