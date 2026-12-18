import { gameDay } from "../../shared/game-day.js";
import type { PlayerService } from "../players/player.service.js";
import type { LoyaltyRepository } from "./loyalty.repository.js";

/**
 * Loyalty (fidelidade). Every game day on which a character of the account
 * plays counts once, for the whole account. Each 7 days raise the loyalty
 * level, up to 10, and each level gives 1% more experience in the stages.
 */
export const LOYALTY_RULES = {
  daysPerLevel: 7,
  maxLevel: 10,
  experiencePercentPerLevel: 1,
  titles: [
    "Recém-chegado", "Visitante", "Conhecido", "Amigo da cidade", "Morador", "Veterano",
    "Guardião", "Pilar da cidade", "Lenda local", "Herói do portal", "Patrono",
  ],
} as const;

export function loyaltyLevel(days: number): number {
  return Math.min(LOYALTY_RULES.maxLevel, Math.floor(Math.max(0, days) / LOYALTY_RULES.daysPerLevel));
}

export class LoyaltyService {
  constructor(
    private readonly loyalty: LoyaltyRepository,
    private readonly players: PlayerService,
    private readonly now: () => number = Date.now,
  ) {}

  /** Counts today for the account; safe to call many times a day. */
  async markPlayed(accountId: number) {
    await this.loyalty.markDay(accountId, gameDay(this.now()));
  }

  /** How much more experience the account's characters get, as a multiplier (1.0 to 1.1). */
  async experienceMultiplier(accountId: number) {
    const level = loyaltyLevel(await this.loyalty.countDays(accountId));
    return 1 + (level * LOYALTY_RULES.experiencePercentPerLevel) / 100;
  }

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const today = gameDay(this.now());
    const [days, playedToday] = await Promise.all([this.loyalty.countDays(accountId), this.loyalty.hasDay(accountId, today)]);
    const level = loyaltyLevel(days);
    const max = level >= LOYALTY_RULES.maxLevel;
    return {
      days,
      level,
      title: LOYALTY_RULES.titles[level],
      experienceBonusPercent: level * LOYALTY_RULES.experiencePercentPerLevel,
      nextLevelAt: max ? null : (level + 1) * LOYALTY_RULES.daysPerLevel,
      nextTitle: max ? null : LOYALTY_RULES.titles[level + 1],
      playedToday,
      rules: { daysPerLevel: LOYALTY_RULES.daysPerLevel, maxLevel: LOYALTY_RULES.maxLevel, experiencePercentPerLevel: LOYALTY_RULES.experiencePercentPerLevel },
    };
  }
}
