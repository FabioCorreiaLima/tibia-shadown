import { randomUUID } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, NotFoundError } from "../../shared/errors.js";
import { consoleLog, type Log } from "../../shared/log.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import type { DailyBossService } from "../daily-boss/daily-boss.service.js";
import type { DailyCreatureService } from "../daily-creature/daily-creature.service.js";
import type { DailyTaskService } from "../daily-tasks/daily-task.service.js";
import { eventBonuses } from "../events/timed-events.js";
import { GEM_RULES, type GemService } from "../gems/gem.service.js";
import { GOLD_RULES, type GoldService } from "../gold/gold.service.js";
import type { IdleTrainingRepository } from "../idle-training/idle-training.repository.js";
import type { LootService } from "../inventory/loot.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { LoyaltyService } from "../loyalty/loyalty.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import type { StaminaService, StaminaView } from "../stamina/stamina.service.js";
import type { WearService } from "../wear/wear.service.js";
import { LootPlans } from "./loot-plans.js";
import { EXPERIENCE_RULES, runExperience, stageShare } from "./run-experience.js";
import { HUNT_SECONDS, RUN_TTL_MS, settleRun } from "./stage-run.js";
import type { OpenStageRun, LeaderboardEntry, Stage, StageRepository } from "./stage.repository.js";

/**
 * Danger levels: after clearing a stage at one level, the next one opens.
 * The game makes monsters stronger and leave more experience; the server
 * checks which levels are open and pays the extra gems.
 */
export const DANGER_RULES = {
  /** The strongest stage is of level 120: the last levels are for characters far above it. */
  maxLevel: 10,
  monsterHealthPerLevel: 0.3,
  monsterDamagePerLevel: 0.15,
  experiencePerLevel: 0.25,
  gemsPerLevel: 2,
} as const;

/** Stages and their drops only change by hand, on the site or in a migration. */
const STAGES_TTL_MS = 60_000;
const DROPS_TTL_MS = 5 * 60_000;
/** A record shows in the table of its stage this long after, at most: each one goes through every hunt in that stage. */
const LEADERBOARD_TTL_MS = 30_000;

export interface StageDeps {
  stages: StageRepository;
  players: PlayerService;
  gems: GemService;
  gold: GoldService;
  items: PlayerItemsService;
  loot: LootService;
  wear: WearService;
  dailyTasks: DailyTaskService;
  dailyCreature: DailyCreatureService;
  /** Who trains or hunts offline can't hunt here at the same time. */
  offline: Pick<IdleTrainingRepository, "find">;
  stamina: StaminaService;
  loyalty: LoyaltyService;
  /** Left out by tests that count gems exactly. */
  dailyBoss?: DailyBossService;
  /** Ending a run records it and pays for it in one transaction. */
  uow: UnitOfWork;
  now?: () => number;
  log?: Log;
}

/**
 * Stage rules: which ones a character may enter and how runs are recorded.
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
  private readonly allStages: TtlCache<Stage[]>;
  private readonly leaderboards: TtlCache<LeaderboardEntry[]>;
  private readonly allDrops: TtlCache<Awaited<ReturnType<StageService["readDrops"]>>>;

  constructor(private readonly deps: StageDeps) {
    this.stages = deps.stages;
    this.players = deps.players;
    this.now = deps.now ?? Date.now;
    this.log = deps.log ?? consoleLog;
    this.allStages = new TtlCache(STAGES_TTL_MS, this.now);
    this.leaderboards = new TtlCache(LEADERBOARD_TTL_MS, this.now);
    this.allDrops = new TtlCache(DROPS_TTL_MS, this.now);
  }

  /**
   * Starts the server's clock for a run, or answers with the run the character
   * just started by entering the same stage in the online world.
   */
  async startRun(accountId: number, playerId: number, stageId: string, danger = 0) {
    const online = await this.onlineRun(playerId);
    const run = online && online.stageId === stageId && online.danger === danger
      ? (await this.assertCanEnter(accountId, playerId, stageId, danger), online)
      : (await this.openRun(accountId, playerId, stageId, danger)).run;
    return { runId: run.id, stageId, danger, startedAt: run.startedAt.toISOString() };
  }

  /** Starts a run from the online world and says what the hunt will drop, so the game can show it. */
  async enterOnline(accountId: number, playerId: number, stageId: string, danger = 0) {
    const { run, stamina } = await this.openRun(accountId, playerId, stageId, danger);
    this.onlineRuns.set(playerId, run.id);
    const loot = this.plans.get(playerId, stageId, danger)
      ?? this.plans.keep(playerId, stageId, danger, await this.deps.loot.rollLoot(await this.requireStage(stageId), danger));
    return { runId: run.id, loot, stamina };
  }

  /** Forgets this run, unpaid and with its stamina spent: the character walked out before the end. */
  async leaveRun(playerId: number, runId: string) {
    if (this.onlineRuns.get(playerId) === runId) this.onlineRuns.delete(playerId);
    await this.stages.takeRun(runId);
  }

  private async openRun(accountId: number, playerId: number, stageId: string, danger: number): Promise<{ run: OpenStageRun; stamina: StaminaView }> {
    await this.assertCanEnter(accountId, playerId, stageId, danger);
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
      claimedCleared: boolean, claimedKills: number) {
    // Ownership first, so nobody can use up another character's run.
    await this.players.getOwned(accountId, playerId);
    const stage = await this.requireStage(stageId);
    // Playing a stage counts the day for loyalty.
    await this.quietly("loyalty day", () => this.deps.loyalty.markPlayed(accountId));
    const bonus = eventBonuses(this.now());
    const [loyal, creature] = await Promise.all([
      this.deps.loyalty.experienceMultiplier(accountId), this.deps.dailyCreature.experienceMultiplier(stageId)]);
    const experienceMultiplier = bonus.experienceMultiplier * loyal * creature;

    const done = await this.deps.uow.run(async () => {
      const player = await this.players.lockOwned(accountId, playerId);
      const run = await this.stages.takeRun(runId);
      if (!run || run.playerId !== playerId || run.stageId !== stageId || this.expired(run)) throw runNotOpen();
      const { danger } = run;
      const plan = this.plans.get(playerId, stageId, danger) ?? (await this.deps.loot.rollLoot(stage, danger));
      const settled = settleRun(this.now() - run.startedAt.getTime(), claimedCleared, claimedKills);
      // Experience is worked out here, from the kills the server already capped.
      const baseExperience = runExperience(settled.kills, stage.levelRequired, danger, DANGER_RULES.experiencePerLevel);
      const result = { ...settled, experienceGained: Math.round(baseExperience * experienceMultiplier) };
      const progress = await this.stages.recordRun(playerId, stageId, result, danger);
      const firstClear = result.cleared && progress.clears === 1;
      const gems = await this.deps.gems.rewardRun(playerId, stageId, runId, result.cleared, firstClear, danger * DANGER_RULES.gemsPerLevel + bonus.clearGems);
      const experience = await this.players.grantExperience(playerId, result.experienceGained);
      const gold = await this.deps.gold.rewardRun(playerId, runId, result.kills, danger);
      const earned = await this.deps.items.grantLoot(playerId, plan, result.kills, result.cleared);
      // Win or lose, the hunt spends one use of what the character wore.
      const gear = await this.deps.wear.spendUse(playerId, earned.items.equipment);
      return { player, danger, plan, result, progress, gems, experience, gold, ...earned, gear };
    });
    this.onlineRuns.delete(playerId);
    if (done.result.cleared || done.plan.drops.some((d) => d.kill <= done.result.kills)) this.plans.spend(playerId, stageId, done.danger);

    // The run is saved and paid; a failure here only costs that extra.
    // Both go by the level the character entered with.
    // The plan stays here: what didn't fall may still wait for the next hunt.
    const { player, plan: _plan, result, gems, ...rest } = done;
    const boss = await this.quietly("daily boss", async () => this.deps.dailyBoss?.recordRun(player, stageId, result.cleared));
    await this.quietly("daily tasks", () => this.deps.dailyTasks.recordRun(player, result));
    return {
      ...rest, result, events: bonus.events, dailyBossGems: boss?.gained ?? 0,
      gems: { gained: gems.gained + (boss?.gained ?? 0), balance: boss?.balance ?? gems.balance },
    };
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

  list(): Promise<Stage[]> {
    return this.allStages.get("all", () => this.stages.list());
  }

  /** What the portal shows before the trip: how long the hunt is, what it pays and what can drop. */
  async info(stageId: string) {
    const stage = await this.requireStage(stageId);
    return {
      stageId: stage.id,
      levelRequired: stage.levelRequired,
      huntSeconds: HUNT_SECONDS,
      experiencePerKill: EXPERIENCE_RULES.experiencePerKill * stageShare(stage.levelRequired),
      goldPerKill: GOLD_RULES.perKill,
      clearGems: GEM_RULES.stageClear,
      firstClearGems: GEM_RULES.firstClear,
      loot: await this.deps.loot.possibleLoot(stage),
    };
  }

  /** Who drops what in every stage, for the item catalogue of the game. Kept for a while: it reads every list. */
  drops() {
    return this.allDrops.get("all", () => this.readDrops());
  }

  private async readDrops() {
    const stages = [];
    for (const stage of await this.list()) {
      if (!stage.available) continue;
      const { monsters, boss } = await this.deps.loot.possibleLoot(stage);
      stages.push({
        stageId: stage.id,
        monsters: monsters.creatures.map((c) => ({ name: c.name, items: c.items.map((i) => i.id) })),
        boss: [...boss.materials, ...(boss.key ? [boss.key.id] : []), ...boss.items.map((i) => i.id)],
      });
    }
    return stages;
  }

  async leaderboard(stageId: string, limit = 20) {
    await this.requireStage(stageId);
    return this.leaderboards.get(`${stageId}:${limit}`, () => this.stages.leaderboard(stageId, limit));
  }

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
    const cleared = new Map((await this.stages.listDanger(player.id)).map((d) => [d.stageId, d.bestCleared]));
    const items = (await this.list()).map((s) => {
      const bestCleared = cleared.get(s.id) ?? -1;
      return { stageId: s.id, bestCleared, unlocked: player.isGm ? DANGER_RULES.maxLevel : Math.min(DANGER_RULES.maxLevel, bestCleared + 1) };
    });
    return { rules: DANGER_RULES, items };
  }

  /** Throws unless this character may enter the stage now, at this danger level. */
  async assertCanEnter(accountId: number, playerId: number, stageId: string, danger = 0) {
    const player = await this.players.getOwned(accountId, playerId);
    const stage = await this.requireStage(stageId);
    if (!stage.available) throw new AppError("This stage is not open yet", 422, "STAGE_LOCKED");
    if (player.level < stage.levelRequired) {
      throw new AppError(`This stage needs level ${stage.levelRequired}`, 422, "LEVEL_TOO_LOW");
    }
    if (!Number.isInteger(danger) || danger < 0 || danger > DANGER_RULES.maxLevel) {
      throw new AppError("Unknown danger level", 422, "DANGER_INVALID");
    }
    if (danger > 0 && !player.isGm) {
      const best = (await this.stages.listDanger(playerId)).find((d) => d.stageId === stageId)?.bestCleared ?? -1;
      if (danger > best + 1) {
        throw new AppError(`Clear danger ${danger - 1} in this stage first`, 422, "DANGER_LOCKED");
      }
    }
    return stage;
  }

  /** Pays for a revive in an open run; once per run. */
  async revive(accountId: number, playerId: number, stageId: string, runId: string) {
    await this.players.getOwned(accountId, playerId);
    const run = await this.stages.findRun(runId);
    if (!run || run.playerId !== playerId || run.stageId !== stageId || this.expired(run)) throw runNotOpen();
    return this.deps.gems.spendRevive(playerId, runId);
  }

  private async requireStage(stageId: string) {
    const stage = (await this.list()).find((s) => s.id === stageId);
    if (!stage) throw new NotFoundError("Stage");
    return stage;
  }
}

const runNotOpen = () => new AppError("This run was not started or has already ended", 409, "RUN_NOT_OPEN");
