import { AppError, NotFoundError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import { randomUUID } from "node:crypto";
import type { StageRepository, StageRunResult } from "./stage.repository.js";
import { RUN_LIMITS, settleRun } from "./stage-run.js";

/** A run the server started timing, waiting for the game to say how it ended. */
interface OpenRun {
  accountId: number;
  playerId: number;
  stageId: string;
  startedAt: number;
}

/** Runs left open longer than this are forgotten. */
const RUN_TTL_MS = 2 * 60 * 60 * 1000;

/** Stage rules: which ones a character may enter and how runs are recorded. */
export class StageService {
  /** One open run per character, keyed by run id. Lives in this process only. */
  private readonly open = new Map<string, OpenRun>();

  constructor(
    private readonly stages: StageRepository,
    private readonly players: PlayerService,
    private readonly now: () => number = Date.now,
  ) {}

  /** Starts the server's clock for a run played outside the online world. */
  async startRun(accountId: number, playerId: number, stageId: string) {
    await this.assertCanEnter(accountId, playerId, stageId);
    const startedAt = this.now();
    for (const [id, run] of this.open) {
      if (run.playerId === playerId || startedAt - run.startedAt > RUN_TTL_MS) this.open.delete(id);
    }
    const runId = randomUUID();
    this.open.set(runId, { accountId, playerId, stageId, startedAt });
    return { runId, stageId, startedAt: new Date(startedAt).toISOString() };
  }

  /** Ends a run started with startRun; the time is the server's, not the game's. */
  async finishRun(accountId: number, playerId: number, stageId: string, runId: string,
      claimedCleared: boolean, claimedKills: number) {
    const run = this.open.get(runId);
    if (!run || run.accountId !== accountId || run.playerId !== playerId || run.stageId !== stageId
        || this.now() - run.startedAt > RUN_TTL_MS) {
      throw new AppError("This run was not started or has already ended", 409, "RUN_NOT_OPEN");
    }
    this.open.delete(runId);
    const result = settleRun(this.now() - run.startedAt, claimedCleared, claimedKills, RUN_LIMITS);
    const progress = await this.recordRun(accountId, playerId, stageId, result);
    return { result, progress };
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
    return this.stages.recordRun(playerId, stageId, result);
  }

  private async requireStage(stageId: string) {
    const stage = await this.stages.findById(stageId);
    if (!stage) throw new NotFoundError("Stage");
    return stage;
  }
}
