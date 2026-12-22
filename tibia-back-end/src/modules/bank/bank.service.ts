import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import { gameDay, nextGameDay } from "../../shared/game-day.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { BankRepository } from "./bank.repository.js";

export const BANK_RULES = {
  /** What the gold in the bank earns each time the game day turns. */
  dailyPercent: 1,
  /** Most gold earned in one day. */
  dailyMax: 1000,
  /** Days paid at most to who stays away. */
  maxDays: 30,
} as const;

const DAY_MS = 86_400_000;

/** What this much gold earns in one day. */
export function dailyInterest(balance: number): number {
  return Math.min(BANK_RULES.dailyMax, Math.floor((balance * BANK_RULES.dailyPercent) / 100));
}

/**
 * The banker keeps gold apart from what the character carries, and it earns
 * interest for every turn of the game day. There is no nightly job: the days
 * since the last visit are paid when the character next comes to the bank.
 */
export class BankService {
  constructor(
    private readonly bank: BankRepository,
    private readonly players: PlayerService,
    private readonly gold: GoldService,
    /** The gold leaves one place and enters the other in one transaction. */
    private readonly uow: UnitOfWork,
    private readonly clock: () => number = Date.now,
  ) {}

  async status(accountId: number, playerId: number) {
    return this.visit(accountId, playerId, async () => {});
  }

  async deposit(accountId: number, playerId: number, amount: number) {
    return this.visit(accountId, playerId, async () => {
      await this.gold.spend(playerId, amount, "bank_deposit", null, "This deposit");
      await this.bank.grant(playerId, amount, "deposit", null);
    });
  }

  async withdraw(accountId: number, playerId: number, amount: number) {
    return this.visit(accountId, playerId, async () => {
      const taken = await this.bank.spend(playerId, amount, "withdraw", null);
      if (!taken.done) throw new AppError("There isn't that much in the bank", 422, "NOT_ENOUGH_IN_BANK");
      await this.gold.grant(playerId, amount, "bank_withdraw", null);
    });
  }

  /** Pays the interest owed, then does what the character came for. */
  private async visit(accountId: number, playerId: number, work: () => Promise<void>) {
    await this.players.getOwned(accountId, playerId);
    return this.uow.run(async () => {
      await this.players.lock(playerId);
      const interest = await this.payInterest(playerId);
      await work();
      const balance = await this.bank.balance(playerId);
      return {
        rules: BANK_RULES, bank: balance, gold: await this.gold.balance(playerId), interest,
        next: { amount: dailyInterest(balance), at: nextGameDay(this.clock()).toISOString() },
      };
    });
  }

  private async payInterest(playerId: number): Promise<number> {
    const today = gameDay(this.clock());
    const last = await this.bank.interestDay(playerId);
    if (last !== null && last >= today) return 0;
    let total = 0;
    if (last !== null) {
      const start = await this.bank.balance(playerId);
      const days = Math.min(BANK_RULES.maxDays, Math.round((Date.parse(today) - Date.parse(last)) / DAY_MS));
      for (let day = 0; day < days; day++) total += dailyInterest(start + total);
    }
    if (total > 0) await this.bank.grant(playerId, total, "interest", today);
    await this.bank.setInterestDay(playerId, today);
    return total;
  }
}
