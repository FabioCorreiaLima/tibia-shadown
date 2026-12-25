import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import { DANGER_RULES, highestOpen } from "./danger-rules.js";
import type { StageCatalog } from "./stage-catalog.js";
import type { StageDanger, StageRepository } from "./stage.repository.js";

/** What each character has done in the stages, and which ones it may enter. */
export class StageAccess {
  constructor(
    private readonly stages: Pick<StageRepository, "listProgress" | "listDanger">,
    private readonly catalog: Pick<StageCatalog, "require" | "list">,
    private readonly players: PlayerService,
  ) {}

  async progress(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.stages.listProgress(playerId);
  }

  /** The danger level each stage is open to for this character. */
  async dangerLevels(accountId: number, playerId: number) {
    return this.dangerLevelsOf(await this.players.getOwned(accountId, playerId));
  }

  /** The same for other services (ownership already checked). */
  async dangerLevelsOf(player: Player) {
    const won = await this.stages.listDanger(player.id);
    const items = (await this.catalog.list()).map(({ id }) => {
      const record = recordIn(won, id);
      return { ...record, unlocked: player.isGm ? DANGER_RULES.maxLevel : highestOpen(record) };
    });
    return { rules: DANGER_RULES, items };
  }

  /** Throws unless this character may enter the stage now, at this danger level. */
  async assertCanEnter(accountId: number, playerId: number, stageId: string, danger = 0) {
    const player = await this.players.getOwned(accountId, playerId);
    const stage = await this.catalog.require(stageId);
    if (!stage.available) throw new AppError("This stage is not open yet", 422, "STAGE_LOCKED");
    if (player.level < stage.levelRequired) {
      throw new AppError(`This stage needs level ${stage.levelRequired}`, 422, "LEVEL_TOO_LOW");
    }
    if (!Number.isInteger(danger) || danger < 0 || danger > DANGER_RULES.maxLevel) {
      throw new AppError("Unknown danger level", 422, "DANGER_INVALID");
    }
    if (danger > 0 && !player.isGm) {
      const open = highestOpen(recordIn(await this.stages.listDanger(playerId), stageId));
      if (open === 0) throw new AppError(`Win this stage ${DANGER_RULES.winsToOpen} times first`, 422, "DANGER_CLOSED");
      if (danger > open) throw new AppError(`Clear danger ${danger - 1} in this stage first`, 422, "DANGER_LOCKED");
    }
    return stage;
  }
}

/** What was won in this stage; nothing yet when it has no record. */
function recordIn(won: StageDanger[], stageId: string): StageDanger {
  return won.find((d) => d.stageId === stageId) ?? { stageId, bestCleared: -1, wins: 0 };
}
