import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { GoldService } from "../gold/gold.service.js";
import type { LootService } from "../inventory/loot.service.js";
import type { LootFilterService } from "../loot-filter/loot-filter.service.js";
import type { PlayerService } from "../players/player.service.js";
import { assertUnlocked } from "../players/unlock-rules.js";
import type { SkillService } from "../skills/skill.service.js";
import type { StageAccess } from "../stages/stage-access.js";
import type { Stage, StageRepository } from "../stages/stage.repository.js";
import type { StageCatalog } from "../stages/stage-catalog.js";
import type { StaminaService } from "../stamina/stamina.service.js";
import type { WearService } from "../wear/wear.service.js";
import { bestRarityAt, gainsOf, paceOf } from "./idle-training-rules.js";
import type { IdleTrainingRepository, OfflineSession } from "./idle-training.repository.js";

interface IdleTrainingDeps {
  sessions: IdleTrainingRepository;
  players: PlayerService;
  runs: Pick<StageRepository, "dropRuns">;
  access: Pick<StageAccess, "assertCanEnter">;
  catalog: Pick<StageCatalog, "find">;
  stamina: StaminaService;
  gold: GoldService;
  lootFilter: Pick<LootFilterService, "deliver">;
  skills: Pick<SkillService, "reward">;
  loot: LootService;
  wear: WearService;
  /** Ending the session and paying for it are one transaction. */
  uow: UnitOfWork;
  now?: () => number;
}

/** Characters away from the town, training or hunting while the game may be closed. */
export class IdleTrainingService {
  /** Told when a character leaves the town or comes back, so the online world hides or shows it. */
  onChange: (playerId: number, away: boolean) => void = () => {};
  private readonly now: () => number;

  constructor(private readonly deps: IdleTrainingDeps) {
    this.now = deps.now ?? Date.now;
  }

  async isAway(playerId: number) {
    return (await this.deps.sessions.find(playerId)) !== null;
  }

  async status(accountId: number, playerId: number) {
    await this.deps.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number) {
    return this.describe(await this.deps.sessions.find(playerId));
  }

  /** Leaves to train or, with a stage, to hunt there at normal danger. */
  async start(accountId: number, playerId: number, stageId: string | null = null) {
    const { players, access, sessions, runs, uow } = this.deps;
    const player = await players.getOwned(accountId, playerId);
    if (stageId !== null) {
      assertUnlocked(player, "offlineHunt");
      await access.assertCanEnter(accountId, playerId, stageId);
    }
    const session: OfflineSession = { startedAt: new Date(this.now()), stageId };
    const stamina = await uow.run(async () => {
      await players.lock(playerId);
      if (!(await sessions.start(playerId, session))) {
        throw new AppError("This character is already training or hunting", 409, "TRAINING_ACTIVE");
      }
      // A hunt left open would count at the same time.
      await runs.dropRuns(playerId);
      return this.deps.stamina.spend(accountId, playerId, stageId === null ? "training" : "stage");
    });
    this.onChange(playerId, true);
    return { ...(await this.describe(session)), stamina };
  }

  /** Ends the session and gives what it earned. */
  async claim(accountId: number, playerId: number) {
    const { players, sessions, skills, uow } = this.deps;
    await players.getOwned(accountId, playerId);
    const paid = await uow.run(async () => {
      await players.lock(playerId);
      const session = await sessions.finish(playerId);
      if (!session) throw new AppError("This character is not training", 409, "TRAINING_NOT_ACTIVE");
      const elapsedMs = this.now() - session.startedAt.getTime();
      const stage = await this.stageOf(session);
      const gains = gainsOf(elapsedMs, paceOf(stage?.levelRequired ?? null));
      return {
        stageId: session.stageId,
        elapsedSeconds: Math.max(0, Math.floor(elapsedMs / 1000)),
        kills: gains.kills,
        experience: await players.grantExperience(playerId, gains.experience),
        training: await skills.reward(playerId, gains.training),
        ...(stage && gains.kills > 0 && (await this.payHunt(playerId, stage, session.startedAt, gains))),
      };
    });
    this.onChange(playerId, false);
    return paid;
  }

  /** The gold and the drops of a hunt. No boss, no bonus of the day and no place in the ranking. */
  private async payHunt(playerId: number, stage: Stage, startedAt: Date, { gold, kills }: { gold: number; kills: number }) {
    const plan = await this.deps.loot.rollLoot(stage, 0, bestRarityAt(stage.levelRequired));
    const ref = `offline:${startedAt.getTime()}`;
    const paid = await this.deps.gold.grant(playerId, gold, "stage_run", ref);
    const { balance, ...earned } = await this.deps.lootFilter.deliver(playerId, plan, { kills, cleared: false }, ref);
    return { gold: { gained: gold, balance: balance ?? paid }, ...earned, gear: await this.deps.wear.spendUse(playerId, earned.items.equipment) };
  }

  /** The stage of the hunt; null while training. */
  private async stageOf(session: OfflineSession | null): Promise<Stage | null> {
    if (!session || session.stageId === null) return null;
    return this.deps.catalog.find(session.stageId);
  }

  private async describe(session: OfflineSession | null) {
    const elapsedMs = session ? this.now() - session.startedAt.getTime() : 0;
    const pace = paceOf((await this.stageOf(session))?.levelRequired ?? null);
    const { experience, gold, training } = gainsOf(elapsedMs, pace);
    return {
      rules: pace,
      training: session !== null,
      stageId: session?.stageId ?? null,
      startedAt: session?.startedAt.toISOString() ?? null,
      elapsedSeconds: Math.max(0, Math.floor(elapsedMs / 1000)),
      experienceReady: experience,
      goldReady: gold,
      trainingReady: training,
    };
  }
}
