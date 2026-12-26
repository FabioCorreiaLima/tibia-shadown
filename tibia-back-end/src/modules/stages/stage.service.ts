import { randomUUID } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import { consoleLog, type Log } from "../../shared/log.js";
import type { BestiaryService } from "../bestiary/bestiary.service.js";
import type { DailyBossService } from "../daily-boss/daily-boss.service.js";
import type { DailyCreatureService } from "../daily-creature/daily-creature.service.js";
import type { DailyTaskService } from "../daily-tasks/daily-task.service.js";
import { eventBonuses } from "../events/timed-events.js";
import type { GemService } from "../gems/gem.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { IdleTrainingRepository } from "../idle-training/idle-training.repository.js";
import type { LootService } from "../inventory/loot.service.js";
import type { LootFilterService } from "../loot-filter/loot-filter.service.js";
import type { LoyaltyService } from "../loyalty/loyalty.service.js";
import type { PlayerService } from "../players/player.service.js";
import { runPoints } from "../skills/skill-rules.js";
import type { SkillService } from "../skills/skill.service.js";
import type { StaminaService, StaminaView } from "../stamina/stamina.service.js";
import type { VipService } from "../vip/vip.service.js";
import type { WearService } from "../wear/wear.service.js";
import { DANGER_RULES } from "./danger-rules.js";
import { LootPlans } from "./loot-plans.js";
import { runExperience } from "./run-experience.js";
import type { StageAccess } from "./stage-access.js";
import type { StageCatalog } from "./stage-catalog.js";
import { RUN_TTL_MS, settleRun } from "./stage-run.js";
import type { OpenStageRun, Stage, StageRepository, StageRunResult } from "./stage.repository.js";

interface StageDeps {
  stages: StageRepository;
  catalog: StageCatalog;
  access: StageAccess;
  players: PlayerService;
  gems: GemService;
  gold: GoldService;
  lootFilter: Pick<LootFilterService, "deliver">;
  skills: Pick<SkillService, "reward">;
  loot: LootService;
  wear: WearService;
  dailyTasks: DailyTaskService;
  dailyCreature: DailyCreatureService;
  /** Who trains or hunts offline can't hunt here at the same time. */
  offline: Pick<IdleTrainingRepository, "find">;
  stamina: StaminaService;
  loyalty: LoyaltyService;
  vip: Pick<VipService, "experienceMultiplier">;
  bestiary: Pick<BestiaryService, "recordRun">;
  dailyBoss: DailyBossService;
  /** Ending a run records it and pays for it in one transaction. */
  uow: UnitOfWork;
  now?: () => number;
  log?: Log;
}

/** How a run ended, as the game tells it. The server caps the kills by the time played; `monsters` says how many of each kind they were. */
export interface RunClaim { cleared: boolean; kills: number; fortune: number; monsters: Record<string, number> }

/**
 * The runs in the stages: how they start, end, are recorded and paid.
 * A character has one open run at a time, saved in the database. The online
 * world and the HTTP routes share it, so a hunt pays once whichever way its
 * end arrives, even if the socket drops or the server restarts in the middle.
 */
export class StageService {
  private readonly stages: StageRepository;
  private readonly players: PlayerService;
  private readonly now: () => number;
  private readonly log: Log;
  private readonly plans = new LootPlans();
  /** The run each character has open from the online world. */
  private readonly onlineRuns = new Map<number, string>();

  constructor(private readonly deps: StageDeps) {
    this.stages = deps.stages;
    this.players = deps.players;
    this.now = deps.now ?? Date.now;
    this.log = deps.log ?? consoleLog;
  }

  /**
   * Starts the server's clock for a run, or answers with the run the character
   * just started by entering the same stage in the online world.
   */
  async startRun(accountId: number, playerId: number, stageId: string, danger = 0) {
    const online = await this.onlineRun(playerId);
    const run = online && online.stageId === stageId && online.danger === danger
      ? (await this.deps.access.assertCanEnter(accountId, playerId, stageId, danger), online)
      : (await this.openRun(accountId, playerId, stageId, danger)).run;
    return { runId: run.id, stageId, danger, startedAt: run.startedAt.toISOString() };
  }

  /** Starts a run from the online world and says what the hunt will drop, so the game can show it. */
  async enterOnline(accountId: number, playerId: number, stageId: string, danger = 0) {
    const { run, stamina } = await this.openRun(accountId, playerId, stageId, danger);
    this.onlineRuns.set(playerId, run.id);
    const loot = this.plans.get(playerId, stageId, danger)
      ?? this.plans.keep(playerId, stageId, danger, await this.deps.loot.rollLoot(await this.deps.catalog.require(stageId), danger));
    return { runId: run.id, loot, stamina };
  }

  /** Forgets this run, unpaid and with its stamina spent: the character walked out before the end. */
  async leaveRun(playerId: number, runId: string) {
    if (this.onlineRuns.get(playerId) === runId) this.onlineRuns.delete(playerId);
    await this.stages.takeRun(runId);
  }

  private async openRun(accountId: number, playerId: number, stageId: string, danger: number): Promise<{ run: OpenStageRun; stamina: StaminaView }> {
    await this.deps.access.assertCanEnter(accountId, playerId, stageId, danger);
    const startedAt = this.now();
    const run: OpenStageRun = { id: randomUUID(), playerId, stageId, danger, startedAt: new Date(startedAt) };
    const stamina = await this.deps.uow.run(async () => {
      await this.players.lock(playerId);
      if (await this.deps.offline.find(playerId)) {
        throw new AppError("Come back from training or hunting offline first", 422, "TRAINING_ACTIVE");
      }
      await this.stages.openRun(run, new Date(startedAt - RUN_TTL_MS));
      return this.deps.stamina.spend(accountId, playerId, "stage");
    });
    this.onlineRuns.delete(playerId);
    return { run, stamina };
  }

  private async onlineRun(playerId: number) {
    const id = this.onlineRuns.get(playerId);
    if (!id) return null;
    const run = await this.stages.findRun(id);
    if (run && !this.expired(run)) return run;
    this.onlineRuns.delete(playerId);
    return null;
  }

  private expired(run: OpenStageRun) {
    return this.now() - run.startedAt.getTime() > RUN_TTL_MS;
  }

  /**
   * Ends an open run: the time is the server's, not the game's. Taking the run,
   * recording it and paying for it are one transaction, so a failure leaves the
   * run open to be sent again, and a run can never pay twice.
   */
  async finishRun(accountId: number, playerId: number, stageId: string, runId: string,
      { cleared: claimedCleared, kills: claimedKills, fortune, monsters }: RunClaim) {
    // Ownership first, so nobody can use up another character's run.
    await this.players.getOwned(accountId, playerId);
    const stage = await this.deps.catalog.require(stageId);
    // Playing a stage counts the day for loyalty.
    await this.quietly("loyalty day", () => this.deps.loyalty.markPlayed(accountId));
    const bonus = eventBonuses(this.now());
    const [loyal, creature, vip] = await Promise.all([
      this.deps.loyalty.experienceMultiplier(accountId), this.deps.dailyCreature.experienceMultiplier(stageId),
      this.deps.vip.experienceMultiplier(playerId)]);
    const experienceMultiplier = bonus.experienceMultiplier * loyal * creature * vip;

    const done = await this.deps.uow.run(async () => {
      const player = await this.players.lockOwned(accountId, playerId);
      const run = await this.stages.takeRun(runId);
      if (!run || run.playerId !== playerId || run.stageId !== stageId || this.expired(run)) throw runNotOpen();
      const settled = settleRun(this.now() - run.startedAt.getTime(), claimedCleared, claimedKills);
      return { player, danger: run.danger, ...(await this.payRun(run, stage, settled, experienceMultiplier, bonus.goldMultiplier, fortune)) };
    });
    this.onlineRuns.delete(playerId);
    if (done.result.cleared || done.plan.drops.some((d) => d.kill <= done.result.kills)) this.plans.spend(playerId, stageId, done.danger);

    // The run is saved and paid; a failure here only costs that extra.
    // Both go by the level the character entered with.
    // The plan stays here: what didn't fall may still wait for the next hunt.
    const { player, plan: _plan, result, gold, ...rest } = done;
    const boss = await this.quietly("daily boss", async () => this.deps.dailyBoss.recordRun(player, stageId, result.cleared));
    await this.quietly("daily tasks", () => this.deps.dailyTasks.recordRun(player, result));
    const bestiary = await this.quietly("bestiary", () => this.deps.bestiary.recordRun(playerId, stageId, monsters, result.kills));
    return {
      ...rest, result, events: bonus.events, bestiary: bestiary ?? [], dailyBossGold: boss?.gained ?? 0,
      gold: { gained: gold.gained + (boss?.gained ?? 0), balance: boss?.balance ?? gold.balance },
    };
  }

  /** Records a run that ended and pays for it, inside the transaction that took it. */
  private async payRun({ id: runId, playerId, stageId, danger }: OpenStageRun, stage: Stage, settled: StageRunResult,
      experienceMultiplier: number, goldMultiplier: number, fortune: number) {
    const plan = this.plans.get(playerId, stageId, danger) ?? (await this.deps.loot.rollLoot(stage, danger));
    // Experience is worked out here, from the kills the server already capped.
    const baseExperience = runExperience(settled.kills, stage.levelRequired, danger, DANGER_RULES.experiencePerLevel);
    const result = { ...settled, experienceGained: Math.round(baseExperience * experienceMultiplier) };
    const progress = await this.stages.recordRun(playerId, stageId, result, danger);
    const experience = await this.players.grantExperience(playerId, result.experienceGained);
    const gold = await this.deps.gold.rewardRun(playerId, runId, result.kills, danger, goldMultiplier);
    const training = await this.deps.skills.reward(playerId, runPoints(result.kills, result.cleared, danger));
    const { balance, ...earned } = await this.deps.lootFilter.deliver(playerId, plan, { kills: result.kills, cleared: result.cleared, fortune }, `run:${runId}`);
    // Win or lose, the hunt spends one use of what the character wore.
    const gear = await this.deps.wear.spendUse(playerId, earned.items.equipment);
    return { plan, result, progress, experience, training, gold: { ...gold, balance: balance ?? gold.balance }, ...earned, gear };
  }

  /** Runs an extra that must never undo what was already saved; its failure goes to the log. */
  private async quietly<T>(what: string, work: () => Promise<T>): Promise<T | undefined> {
    try {
      return await work();
    } catch (err) {
      this.log.error({ err }, `${what} not counted for a run`);
      return undefined;
    }
  }

  /** Pays for a revive in an open run; once per run. */
  async revive(accountId: number, playerId: number, stageId: string, runId: string) {
    await this.players.getOwned(accountId, playerId);
    const run = await this.stages.findRun(runId);
    if (!run || run.playerId !== playerId || run.stageId !== stageId || this.expired(run)) throw runNotOpen();
    return this.deps.gems.spendRevive(playerId, runId);
  }
}

const runNotOpen = () => new AppError("This run was not started or has already ended", 409, "RUN_NOT_OPEN");
