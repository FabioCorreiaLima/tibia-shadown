import { createHash } from "node:crypto";
import { AppError, NotFoundError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { GemService } from "../gems/gem.service.js";
import type { StageRunResult } from "../stages/stage.repository.js";
import type { DailyTaskRepository } from "./daily-task.repository.js";

/** How the daily tasks work. The day turns at midnight in Brasília (UTC-3). */
export const DAILY_TASK_RULES = {
  perDay: 3,
  dayOffsetHours: -3,
} as const;

/** Three tasks a day for each character, drawn by the server and paid in gems. */
export class DailyTaskService {
  constructor(
    private readonly tasks: DailyTaskRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    private readonly now: () => number = Date.now,
  ) {}

  /** The day's tasks, drawn the first time they are read. */
  async list(accountId: number, playerId: number) {
    const player = await this.players.getOwned(accountId, playerId);
    const day = this.today();
    const drawn = await this.ensureDrawn(playerId, player.level, day);
    const definitions = await this.tasks.definitions();
    const items = drawn.flatMap((p) => {
      const t = definitions.find((d) => d.key === p.key);
      if (!t) return [];
      return [{
        key: t.key, title: t.title, description: t.description, kind: t.kind,
        target: t.target, progress: Math.min(p.progress, t.target), rewardGems: t.rewardGems,
        done: p.progress >= t.target, claimed: p.claimed,
      }];
    });
    return { day, resetsAt: this.nextReset().toISOString(), tasks: items };
  }

  /** Pays a finished task once. */
  async claim(accountId: number, playerId: number, key: string) {
    await this.players.getOwned(accountId, playerId);
    const day = this.today();
    const definition = (await this.tasks.definitions()).find((d) => d.key === key);
    if (!definition) throw new NotFoundError("Daily task");
    const progress = (await this.tasks.day(playerId, day)).find((p) => p.key === key);
    if (!progress) throw new AppError("This task is not one of today's", 422, "TASK_NOT_TODAY");
    if (progress.claimed) throw new AppError("This task was already claimed", 409, "TASK_CLAIMED");
    if (progress.progress < definition.target) throw new AppError("This task is not finished yet", 422, "TASK_NOT_DONE");
    if (!(await this.tasks.claim(playerId, day, key))) {
      throw new AppError("This task was already claimed", 409, "TASK_CLAIMED");
    }
    const reward = await this.gems.rewardDailyTask(playerId, `${day}:${key}`, definition.rewardGems);
    return { key, gained: reward.gained, gems: reward.balance };
  }

  /** Counts a finished run toward the day's tasks. Never fails the run itself. */
  async recordRun(accountId: number, playerId: number, result: StageRunResult) {
    try {
      const player = await this.players.getOwned(accountId, playerId);
      const day = this.today();
      await this.ensureDrawn(playerId, player.level, day);
      await this.tasks.addProgress(playerId, day, "runs", 1);
      if (result.kills > 0) await this.tasks.addProgress(playerId, day, "kills", result.kills);
      if (result.cleared) await this.tasks.addProgress(playerId, day, "clears", 1);
    } catch {
      // The run is already saved; a missed count only costs this run's progress.
    }
  }

  /** The day's date (YYYY-MM-DD) in the game's time zone. */
  today(): string {
    return new Date(this.now() + DAILY_TASK_RULES.dayOffsetHours * 3_600_000).toISOString().slice(0, 10);
  }

  private nextReset(): Date {
    const start = Date.parse(`${this.today()}T00:00:00Z`) - DAILY_TASK_RULES.dayOffsetHours * 3_600_000;
    return new Date(start + 86_400_000);
  }

  private async ensureDrawn(playerId: number, level: number, day: string) {
    let drawn = await this.tasks.day(playerId, day);
    if (drawn.length > 0) return drawn;
    const pool = (await this.tasks.definitions()).filter((d) => d.minLevel <= level);
    // Same character and day always draw the same tasks; another day draws others.
    const order = (key: string) => createHash("sha256").update(`${day}:${playerId}:${key}`).digest("hex");
    const picked = pool.map((d) => ({ key: d.key, rank: order(d.key) }))
      .sort((a, b) => a.rank.localeCompare(b.rank))
      .slice(0, DAILY_TASK_RULES.perDay)
      .map((d) => d.key);
    await this.tasks.draw(playerId, day, picked);
    drawn = await this.tasks.day(playerId, day);
    return drawn;
  }
}
