import { AppError, NotFoundError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { StageRepository, StageRunResult } from "./stage.repository.js";

/** Stage rules: which ones a character may enter and how runs are recorded. */
export class StageService {
  constructor(
    private readonly stages: StageRepository,
    private readonly players: PlayerService,
  ) {}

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
