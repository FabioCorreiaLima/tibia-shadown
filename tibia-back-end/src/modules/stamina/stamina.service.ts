import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import { gameDay } from "../../shared/game-day.js";
import type { VipService } from "../vip/vip.service.js";
import { STAMINA_RULES, type StaminaPlan, type StaminaUse } from "./stamina-rules.js";
import type { StaminaRepository, StoredStamina } from "./stamina.repository.js";

export interface StaminaView {
  current: number;
  max: number;
  secondsPerPoint: number;
  /** Seconds until the next point; 0 when full. */
  nextIn: number;
  costs: Record<StaminaUse, number>;
  /** What the alchemist's potion gives and whether today's was not drunk yet. */
  potion: { points: number; available: boolean };
}

/**
 * What is there now, counted from what was saved. The clock keeps the part of
 * a point already waited for. A row never spent from holds the site's own
 * 2520: more than the plan allows, so it counts as full.
 */
export function refill(saved: StoredStamina | null, plan: StaminaPlan, now: number): StoredStamina {
  const full = { points: plan.max, updatedAt: new Date(now), potionDay: saved?.potionDay ?? null };
  if (!saved) return full;
  const step = plan.secondsPerPoint * 1000;
  const back = Math.floor(Math.max(0, now - saved.updatedAt.getTime()) / step);
  const points = Math.max(0, saved.points) + back;
  return points >= plan.max ? full : { ...full, points, updatedAt: new Date(saved.updatedAt.getTime() + back * step) };
}

export class StaminaService {
  constructor(
    private readonly stamina: StaminaRepository,
    private readonly players: PlayerService,
    private readonly vip: Pick<VipService, "isActive">,
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
  ) {}

  async status(accountId: number, playerId: number): Promise<StaminaView> {
    await this.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number): Promise<StaminaView> {
    const plan = await this.planOf(playerId);
    return this.view(await this.current(playerId, plan), plan);
  }

  /** Takes the price of an adventure. A GM only tests, so theirs never runs out. */
  spend(accountId: number, playerId: number, use: StaminaUse): Promise<StaminaView> {
    return this.change(accountId, playerId, -STAMINA_RULES.costs[use]);
  }

  /** Gives back what an adventure that didn't open had taken. */
  giveBack(accountId: number, playerId: number, use: StaminaUse): Promise<StaminaView> {
    return this.change(accountId, playerId, STAMINA_RULES.costs[use]);
  }

  /** The effect of the potion, once a day; refused when it would give nothing. */
  drinkPotion(accountId: number, playerId: number): Promise<StaminaView> {
    return this.uow.run(async () => {
      await this.players.lockOwned(accountId, playerId);
      const plan = await this.planOf(playerId);
      const before = await this.current(playerId, plan);
      const today = gameDay(this.now());
      if (before.potionDay === today) throw new AppError("One stamina potion a day", 422, "STAMINA_POTION_USED");
      if (before.points >= plan.max) throw new AppError("The stamina is already full", 422, "STAMINA_FULL");
      const after = await this.save(playerId, { ...before, points: before.points + STAMINA_RULES.potion.points, potionDay: today }, plan);
      await this.stamina.drankPotion(playerId, STAMINA_RULES.potion.item, today);
      return after;
    });
  }

  private change(accountId: number, playerId: number, amount: number) {
    return this.uow.run(async () => {
      const player = await this.players.lockOwned(accountId, playerId);
      const plan = await this.planOf(playerId);
      const before = await this.current(playerId, plan);
      if (player.isGm) return this.view(before, plan);
      const points = before.points + amount;
      if (points < 0) throw new AppError("Not enough stamina", 422, "NOT_ENOUGH_STAMINA");
      return this.save(playerId, { ...before, points }, plan);
    });
  }

  private async save(playerId: number, stamina: StoredStamina, plan: StaminaPlan) {
    const after = { ...stamina, points: Math.min(stamina.points, plan.max) };
    await this.stamina.save(playerId, after);
    return this.view(after, plan);
  }

  private async current(playerId: number, plan: StaminaPlan) {
    return refill(await this.stamina.find(playerId), plan, this.now());
  }

  private async planOf(playerId: number): Promise<StaminaPlan> {
    return (await this.vip.isActive(playerId)) ? STAMINA_RULES.vip : STAMINA_RULES.free;
  }

  private view({ points, updatedAt, potionDay }: StoredStamina, { max, secondsPerPoint }: StaminaPlan): StaminaView {
    const waited = Math.floor((this.now() - updatedAt.getTime()) / 1000);
    return {
      current: points, max, secondsPerPoint, nextIn: points >= max ? 0 : secondsPerPoint - waited, costs: STAMINA_RULES.costs,
      potion: { points: STAMINA_RULES.potion.points, available: potionDay !== gameDay(this.now()) },
    };
  }
}
