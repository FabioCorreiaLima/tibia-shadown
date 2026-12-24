import type { StageService } from "../modules/stages/stage.service.js";
import { AppError } from "../shared/errors.js";
import { stageRoom, TOWN, type Session } from "./session.js";

interface PortalDeps {
  stages: StageService;
  isHere: (s: Session) => boolean;
  /** Takes the character out of town, into the room of the stage. */
  enter: (s: Session, room: string) => void;
  backToTown: (s: Session) => void;
  now: () => number;
}

/** The way into the stages and back. The world runs these messages one at a time for each character. */
export class StagePortal {
  constructor(private readonly deps: PortalDeps) {}

  async enter(s: Session, stageId: string, danger: number) {
    // No duel can start while the run is being opened.
    s.departing = true;
    try {
      await this.open(s, stageId, danger);
    } finally {
      s.departing = false;
    }
  }

  private async open(s: Session, stageId: string, danger: number) {
    if (!this.deps.isHere(s)) return;
    if (s.dueling) throw new AppError("You are in a duel", 409, "DUEL_NOT_FREE");
    if (s.room !== TOWN) throw new AppError("Already in a stage", 409, "IN_STAGE");
    if (!s.stageEntries.hit(this.deps.now())) throw new AppError("Wait a moment before entering again", 429, "ENTER_TOO_FAST");
    const { runId, loot, stamina } = await this.deps.stages.enterOnline(s.accountId, s.id, stageId, danger);
    if (!this.deps.isHere(s)) return;
    this.deps.enter(s, stageRoom(stageId));
    s.stage = { id: stageId, runId, danger };
    s.conn.send({ t: "stage_entered", stageId, danger, loot, stamina });
  }

  async leave(s: Session) {
    // Whoever disconnected keeps the run, to end it over HTTP.
    if (!s.stage || !this.deps.isHere(s)) return;
    const { runId } = s.stage;
    this.deps.backToTown(s);
    await this.deps.stages.leaveRun(s.id, runId);
  }

  /** The clock and the kill count are checked by the stage service, never taken on the game's word. */
  async result(s: Session, claimedCleared: boolean, claimedKills: number) {
    const stage = s.stage;
    if (!stage) throw notInStage();
    let done;
    try {
      done = await this.deps.stages.finishRun(s.accountId, s.id, stage.id, stage.runId, claimedCleared, claimedKills);
    } catch (err) {
      // Nothing left to finish there (it took too long, or ended elsewhere): don't leave them stuck in the stage.
      if (err instanceof AppError && err.code === "RUN_NOT_OPEN" && this.deps.isHere(s)) this.deps.backToTown(s);
      throw err;
    }
    if (!this.deps.isHere(s)) return;
    const { result, gems, gold, experience, dailyBossGems, events, loot, lootLost, items, gear } = done;
    s.level = experience.level;
    s.conn.send({
      t: "stage_recorded", stageId: stage.id, cleared: result.cleared, timeSeconds: result.timeSeconds, score: result.score, kills: result.kills,
      gemsGained: gems.gained, gems: gems.balance, goldGained: gold.gained, gold: gold.balance,
      experienceGained: experience.gained, level: experience.level, experience: experience.experience, levelsGained: experience.levelsGained,
      dailyBossGems, events, loot, lootLost, items, gear,
    });
    this.deps.backToTown(s);
  }

  /** Pays for getting back up in the stage this character is in; the server checks the gems. */
  async revive(s: Session) {
    if (!s.stage) throw notInStage();
    const { gems, spent } = await this.deps.stages.revive(s.accountId, s.id, s.stage.id, s.stage.runId);
    s.conn.send({ t: "revived", gems, spent });
  }
}

const notInStage = () => new AppError("Not in a stage", 409, "NOT_IN_STAGE");
