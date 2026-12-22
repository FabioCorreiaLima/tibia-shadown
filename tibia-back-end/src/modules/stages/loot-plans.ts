import type { LootPlan } from "../inventory/player-items.service.js";

/**
 * What each character's next result in each stage and danger level will drop. The game is told
 * on entry, so a plan stays until it pays something: leaving and entering again
 * shows the same drops, never a new roll.
 */
export class LootPlans {
  private readonly plans = new Map<string, LootPlan>();

  constructor(private readonly max = 5_000) {}

  get(playerId: number, stageId: string, danger: number): LootPlan | undefined {
    return this.plans.get(`${playerId}:${stageId}:${danger}`);
  }

  keep(playerId: number, stageId: string, danger: number, plan: LootPlan): LootPlan {
    // The oldest go first, so the memory used never grows past the cap.
    if (this.plans.size >= this.max) this.plans.delete(this.plans.keys().next().value!);
    this.plans.set(`${playerId}:${stageId}:${danger}`, plan);
    return plan;
  }

  spend(playerId: number, stageId: string, danger: number) {
    this.plans.delete(`${playerId}:${stageId}:${danger}`);
  }
}
