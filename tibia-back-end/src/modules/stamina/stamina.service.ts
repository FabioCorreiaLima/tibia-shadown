import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { StaminaRepository, StoredStamina } from "./stamina.repository.js";

/** How much an account's characters can hold and how fast it comes back. */
export interface StaminaPlan {
  max: number;
  secondsPerPoint: number;
}

export const STAMINA_RULES = {
  /** What each adventure takes. */
  costs: { stage: 5, training: 10, raidBoss: 10 },
  /** Every account for now. The VIP's plan goes here, picked in `planOf`. */
  free: { max: 30, secondsPerPoint: 600 } satisfies StaminaPlan as StaminaPlan,
} as const;

export type StaminaUse = keyof typeof STAMINA_RULES.costs;

export interface StaminaView {
  current: number;
  max: number;
  secondsPerPoint: number;
  /** Seconds until the next point; 0 when full. */
  nextIn: number;
  costs: Record<StaminaUse, number>;
}

/**
 * What is there now, counted from what was saved. The clock keeps the part of
 * a point already waited for. A row never spent from holds the site's own
 * 2520: more than the plan allows, so it counts as full.
 */
export function refill(saved: StoredStamina | null, plan: StaminaPlan, now: number): StoredStamina {
  const full = { points: plan.max, updatedAt: new Date(now) };
  if (!saved) return full;
  const step = plan.secondsPerPoint * 1000;
  const back = Math.floor(Math.max(0, now - saved.updatedAt.getTime()) / step);
  const points = Math.max(0, saved.points) + back;
  return points >= plan.max ? full : { points, updatedAt: new Date(saved.updatedAt.getTime() + back * step) };
}

export class StaminaService {
  constructor(
    private readonly stamina: StaminaRepository,
    private readonly players: PlayerService,
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
  ) {}

  async status(accountId: number, playerId: number): Promise<StaminaView> {
    await this.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number): Promise<StaminaView> {
    return this.view(await this.current(playerId));
  }

  /** Takes the price of an adventure. A GM only tests, so theirs never runs out. */
  spend(accountId: number, playerId: number, use: StaminaUse): Promise<StaminaView> {
    return this.change(accountId, playerId, -STAMINA_RULES.costs[use]);
  }

  /** Gives back what an adventure that didn't open had taken. */
  giveBack(accountId: number, playerId: number, use: StaminaUse): Promise<StaminaView> {
    return this.change(accountId, playerId, STAMINA_RULES.costs[use]);
  }

  private change(accountId: number, playerId: number, amount: number) {
    return this.uow.run(async () => {
      const player = await this.players.lockOwned(accountId, playerId);
      const before = await this.current(playerId);
      if (player.isGm) return this.view(before);
      const points = before.points + amount;
      if (points < 0) throw new AppError("Not enough stamina", 422, "NOT_ENOUGH_STAMINA");
      const after = { ...before, points: Math.min(points, this.planOf().max) };
      await this.stamina.save(playerId, after);
      return this.view(after);
    });
  }

  private async current(playerId: number) {
    return refill(await this.stamina.find(playerId), this.planOf(), this.now());
  }

  private planOf(): StaminaPlan {
    return STAMINA_RULES.free;
  }

  private view({ points, updatedAt }: StoredStamina): StaminaView {
    const { max, secondsPerPoint } = this.planOf();
    const waited = Math.floor((this.now() - updatedAt.getTime()) / 1000);
    return { current: points, max, secondsPerPoint, nextIn: points >= max ? 0 : secondsPerPoint - waited, costs: STAMINA_RULES.costs };
  }
}
