import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { GemReason, GemRepository } from "./gem.repository.js";

/** How gems are earned and spent. The game only shows them; these numbers live here. */
export const GEM_RULES = {
  /** Given once to every account, the first time its gems are read. */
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

/** What spending the same `ref` twice means to the player, for things sold once. */
interface AlreadyPaid { message: string; code: string }

export class GemService {
  constructor(
    private readonly gems: GemRepository,
    private readonly players: PlayerService,
  ) {}

  /** The character's gems and what a revive costs. */
  async wallet(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.walletOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async walletOf(playerId: number) {
    return { gems: await this.balanceOf(playerId), reviveCost: GEM_RULES.revive };
  }

  /** The character's gems (with the welcome gems, the first time). */
  async balanceOf(playerId: number) {
    await this.ensureWelcome(playerId);
    return this.gems.balance(playerId);
  }

  /** Gives the welcome gems if the account never had them. Only the first time writes anything. */
  async ensureWelcome(playerId: number) {
    if (await this.gems.has(playerId, "welcome", "welcome")) return;
    await this.gems.grant(playerId, GEM_RULES.welcome, "welcome", "welcome");
  }

  /** Gems for a finished run; `firstClear` is true when this run was the character's first clear of the stage. */
  async rewardRun(playerId: number, stageId: string, runId: string, cleared: boolean, firstClear: boolean, bonus = 0): Promise<GemReward> {
    if (!cleared) return { gained: 0, balance: await this.balanceOf(playerId) };
    // A higher danger level pays a little more for the same clear.
    const clear = await this.reward(playerId, GEM_RULES.stageClear + Math.max(0, Math.floor(bonus)), "stage_clear", `run:${runId}`);
    if (!firstClear) return clear;
    const first = await this.reward(playerId, GEM_RULES.firstClear, "first_clear", stageId);
    return { gained: clear.gained + first.gained, balance: first.balance };
  }

  /** Gives gems for something; `ref` names it (the invasion, the day and task), so it pays once. */
  async reward(playerId: number, amount: number, reason: GemReason, ref: string): Promise<GemReward> {
    await this.ensureWelcome(playerId);
    const change = await this.gems.grant(playerId, amount, reason, ref);
    return { gained: change.done ? amount : 0, balance: change.balance };
  }

  /** Whether this reward was already paid. */
  wasPaid(playerId: number, reason: GemReason, ref: string) {
    return this.gems.has(playerId, reason, ref);
  }

  /**
   * Takes gems for something the server sells and returns the new balance.
   * `ref` names the sale, so it is paid only once: a second try throws `again`.
   */
  async spend(playerId: number, amount: number, reason: GemReason, ref: string, what: string, again: AlreadyPaid) {
    await this.ensureWelcome(playerId);
    const change = await this.gems.spend(playerId, amount, reason, ref);
    if (change.repeated) throw new AppError(again.message, 409, again.code);
    if (!change.done) throw new AppError(`${what} costs ${amount} gems`, 422, "NOT_ENOUGH_GEMS");
    return change.balance;
  }

  /** Takes the revive cost; it can be used only once in each run. */
  async spendRevive(playerId: number, runId: string) {
    const gems = await this.spend(playerId, GEM_RULES.revive, "revive", `run:${runId}`, "A revive",
      { message: "Already revived in this run", code: "REVIVE_USED" });
    return { gems, spent: GEM_RULES.revive };
  }
}
