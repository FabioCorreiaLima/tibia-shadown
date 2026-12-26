import { randomUUID } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { GemService } from "../gems/gem.service.js";
import type { PlayerService } from "../players/player.service.js";
import { STAMINA_RULES } from "../stamina/stamina-rules.js";
import { VIP_RULES } from "./vip-rules.js";
import type { VipRepository } from "./vip.repository.js";

/** The VIP of an account, paid with gems and shared by its characters. */
export class VipService {
  constructor(
    private readonly vip: VipRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    /** Paying and getting the days are one transaction. */
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number) {
    return this.view(await this.vip.untilOf(playerId));
  }

  /** Whether the character's account is VIP now (ownership already checked). */
  async isActive(playerId: number) {
    return this.active(await this.vip.untilOf(playerId));
  }

  /** How much more experience the character gets in the stages, as a multiplier. */
  async experienceMultiplier(playerId: number) {
    return (await this.isActive(playerId)) ? 1 + VIP_RULES.experiencePercent / 100 : 1;
  }

  /** Buys days with gems; they add to the ones left. */
  async buy(accountId: number, playerId: number, planKey: string) {
    const plan = Object.hasOwn(VIP_RULES.plans, planKey) ? VIP_RULES.plans[planKey] : undefined;
    if (!plan) throw new AppError("Unknown VIP plan", 404, "VIP_PLAN_NOT_FOUND");
    return this.uow.run(async () => {
      await this.players.lockOwned(accountId, playerId);
      const gems = await this.gems.spend(playerId, plan.gems, "vip", `${planKey}:${randomUUID()}`, plan.title,
        { message: "This VIP was already paid", code: "VIP_PAID" });
      const until = await this.vip.extend(playerId, plan.days, new Date(this.now()));
      return { vip: this.view(until), spent: plan.gems, gems };
    });
  }

  private active(until: Date | null) {
    return until !== null && until.getTime() > this.now();
  }

  private view(until: Date | null) {
    const active = this.active(until);
    return {
      active,
      until: active ? until!.toISOString() : null,
      plans: Object.entries(VIP_RULES.plans).map(([key, plan]) => ({ key, ...plan })),
      benefits: {
        stamina: STAMINA_RULES.vip,
        experiencePercent: VIP_RULES.experiencePercent,
        marketListings: VIP_RULES.marketListings,
      },
    };
  }
}
