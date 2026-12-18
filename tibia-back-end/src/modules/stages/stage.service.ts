import { AppError, NotFoundError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { GemService } from "../gems/gem.service.js";
import { randomUUID } from "node:crypto";
import type { DailyTaskService } from "../daily-tasks/daily-task.service.js";
import type { StageRepository, StageRunResult } from "./stage.repository.js";
import { RUN_LIMITS, settleRun } from "./stage-run.js";

/** Runs left open longer than this are forgotten. */
const RUN_TTL_MS = 2 * 60 * 60 * 1000;

/** Stage rules: which ones a character may enter and how runs are recorded. */
export class StageService {
  constructor(
    private readonly stages: StageRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    private readonly now: () => number = Date.now,
    private readonly dailyTasks?: DailyTaskService,
  ) {}

  /** Starts the server's clock for a run played outside the online world. */
  async startRun(accountId: number, playerId: number, stageId: string) {
    await this.assertCanEnter(accountId, playerId, stageId);
    const startedAt = this.now();
    const runId = randomUUID();
    // Saved in the database, so the run survives a restart of the server.
    await this.stages.openRun({ id: runId, playerId, stageId, startedAt: new Date(startedAt) }, new Date(startedAt - RUN_TTL_MS));
    return { runId, stageId, startedAt: new Date(startedAt).toISOString() };
  }

  /** Ends a run started with startRun; the time is the server's, not the game's. */
  async finishRun(accountId: number, playerId: number, stageId: string, runId: string,
      claimedCleared: boolean, claimedKills: number) {
    // Ownership first, so nobody can use up another character's run.
    await this.players.getOwned(accountId, playerId);
    const run = await this.stages.takeRun(runId);
    const startedAt = run?.startedAt.getTime() ?? 0;
    if (!run || run.playerId !== playerId || run.stageId !== stageId || this.now() - startedAt > RUN_TTL_MS) {
      throw new AppError("This run was not started or has already ended", 409, "RUN_NOT_OPEN");
    }
    const result = settleRun(this.now() - startedAt, claimedCleared, claimedKills, RUN_LIMITS);
    const { progress, gems } = await this.recordRun(accountId, playerId, stageId, result);
    return { result, progress, gems };
  }

  list() {
    return this.stages.list();
  }

  async leaderboard(stageId: string, limit = 20) {
    await this.requireStage(stageId);
    return this.stages.leaderboard(stageId, limit);
  }

  async progress(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.stages.listProgress(playerId);
  }

  /** Throws unless this character may enter the stage now. */
  async assertCanEnter(accountId: number, playerId: number, stageId: string) {
    const player = await this.players.getOwned(accountId, playerId);
    const stage = await this.requireStage(stageId);
    if (!stage.available) throw new AppError("This stage is not open yet", 422, "STAGE_LOCKED");
    if (player.level < stage.levelRequired) {
      throw new AppError(`This stage needs level ${stage.levelRequired}`, 422, "LEVEL_TOO_LOW");
    }
    return stage;
  }

  async recordRun(accountId: number, playerId: number, stageId: string, result: StageRunResult) {
    await this.assertCanEnter(accountId, playerId, stageId);
    const progress = await this.stages.recordRun(playerId, stageId, result);
    const firstClear = result.cleared && progress.clears === 1;
    const gems = await this.gems.rewardRun(playerId, stageId, result.cleared, firstClear);
    await this.dailyTasks?.recordRun(accountId, playerId, result);
    return { progress, gems };
  }

  /** Pays for a revive in a run started with startRun; once per run. */
  async reviveRun(accountId: number, playerId: number, stageId: string, runId: string) {
    await this.players.getOwned(accountId, playerId);
    const run = await this.stages.findRun(runId);
    if (!run || run.playerId !== playerId || run.stageId !== stageId || this.now() - run.startedAt.getTime() > RUN_TTL_MS) {
      throw new AppError("This run was not started or has already ended", 409, "RUN_NOT_OPEN");
    }
    return this.gems.spendRevive(playerId, `run:${runId}`);
  }

  /** Pays for a revive in a stage entered from the online town; once per entry. */
  async reviveOnline(accountId: number, playerId: number, stageId: string, enteredAt: number) {
    await this.players.getOwned(accountId, playerId);
    return this.gems.spendRevive(playerId, `online:${stageId}:${enteredAt}`);
  }

  private async requireStage(stageId: string) {
    const stage = await this.stages.findById(stageId);
    if (!stage) throw new NotFoundError("Stage");
    return stage;
  }
}
