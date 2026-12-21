import { AppError, NotFoundError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import { GEM_RULES, type GemService } from "../gems/gem.service.js";
import { GOLD_RULES, type GoldService } from "../gold/gold.service.js";
import type { LootPlan, PlayerItemsService } from "../inventory/player-items.service.js";
import { randomUUID } from "node:crypto";
import type { DailyTaskService } from "../daily-tasks/daily-task.service.js";
import type { DailyBossService } from "../daily-boss/daily-boss.service.js";
import type { StageRepository, StageRunResult } from "./stage.repository.js";
import { RUN_LIMITS, settleRun } from "./stage-run.js";
import { EXPERIENCE_RULES, runExperience } from "./run-experience.js";
import { eventBonuses } from "../events/timed-events.js";
import type { LoyaltyService } from "../loyalty/loyalty.service.js";

/**
 * Danger levels: after clearing a stage at one level, the next one opens.
 * The game makes monsters stronger and leave more experience; the server
 * checks which levels are open and pays the extra gems.
 */
export const DANGER_RULES = {
  maxLevel: 5,
  monsterHealthPerLevel: 0.3,
  monsterDamagePerLevel: 0.15,
  experiencePerLevel: 0.25,
  gemsPerLevel: 2,
} as const;

/** Seconds of hunting before the boss comes (the game's own clock). */
const HUNT_SECONDS = 300;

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
    private readonly training?: { isTraining(playerId: number): Promise<boolean> },
    private readonly dailyBoss?: DailyBossService,
    private readonly gold?: GoldService,
    private readonly items?: PlayerItemsService,
    private readonly loyalty?: LoyaltyService,
  ) {}

  /** Starts the server's clock for a run played outside the online world. */
  async startRun(accountId: number, playerId: number, stageId: string, danger = 0) {
    await this.assertCanEnter(accountId, playerId, stageId, danger, true);
    const startedAt = this.now();
    const runId = randomUUID();
    // Saved in the database, so the run survives a restart of the server.
    await this.stages.openRun({ id: runId, playerId, stageId, startedAt: new Date(startedAt), danger }, new Date(startedAt - RUN_TTL_MS));
    return { runId, stageId, danger, startedAt: new Date(startedAt).toISOString() };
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
    const { progress, gems, gold, experience, dailyBossGems, events, loot, lootLost, items } = await this.recordRun(accountId, playerId, stageId, result, run.danger ?? 0);
    return { result: { ...result, experienceGained: experience.gained }, progress, gems, gold, experience, dailyBossGems, events, loot, lootLost, items };
  }

  list() {
    return this.stages.list();
  }

  /** What the portal shows before the trip: how long the hunt is, what it pays and what can drop. */
  async info(stageId: string) {
    const stage = await this.requireStage(stageId);
    return {
      stageId: stage.id,
      levelRequired: stage.levelRequired,
      huntSeconds: HUNT_SECONDS,
      experiencePerKill: EXPERIENCE_RULES.experiencePerKill,
      goldPerKill: GOLD_RULES.perKill,
      clearGems: GEM_RULES.stageClear,
      firstClearGems: GEM_RULES.firstClear,
      loot: (await this.items?.possibleLoot(stage)) ?? null,
    };
  }

  async leaderboard(stageId: string, limit = 20) {
    await this.requireStage(stageId);
    return this.stages.leaderboard(stageId, limit);
  }

  async progress(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.stages.listProgress(playerId);
  }

  /** The danger level each stage is open to for this character. */
  async dangerLevels(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const cleared = new Map((await this.stages.listDanger(playerId)).map((d) => [d.stageId, d.bestCleared]));
    const items = (await this.stages.list()).map((s) => {
      const bestCleared = cleared.get(s.id) ?? -1;
      return { stageId: s.id, bestCleared, unlocked: Math.min(DANGER_RULES.maxLevel, bestCleared + 1) };
    });
    return { rules: DANGER_RULES, items };
  }

  /** Throws unless this character may enter the stage now, at this danger level. */
  async assertCanEnter(accountId: number, playerId: number, stageId: string, danger = 0, entering = false) {
    const player = await this.players.getOwned(accountId, playerId);
    const stage = await this.requireStage(stageId);
    if (!stage.available) throw new AppError("This stage is not open yet", 422, "STAGE_LOCKED");
    if (player.level < stage.levelRequired) {
      throw new AppError(`This stage needs level ${stage.levelRequired}`, 422, "LEVEL_TOO_LOW");
    }
    if (!Number.isInteger(danger) || danger < 0 || danger > DANGER_RULES.maxLevel) {
      throw new AppError("Unknown danger level", 422, "DANGER_INVALID");
    }
    // Only a new entry is blocked by training; a run already under way still counts.
    if (entering && await this.training?.isTraining(playerId)) {
      throw new AppError("Finish idle training before hunting", 422, "TRAINING_ACTIVE");
    }
    if (danger > 0) {
      const best = (await this.stages.listDanger(playerId)).find((d) => d.stageId === stageId)?.bestCleared ?? -1;
      if (danger > best + 1) {
        throw new AppError(`Clear danger ${danger - 1} in this stage first`, 422, "DANGER_LOCKED");
      }
    }
    return stage;
  }

  async recordRun(accountId: number, playerId: number, stageId: string, result: StageRunResult, danger = 0, plan: LootPlan | null = null) {
    const stage = await this.assertCanEnter(accountId, playerId, stageId, danger);
    const player = await this.players.getOwned(accountId, playerId);
    // Experience is worked out here, from the kills the server already capped,
    // and grows during a timed event such as the golden hour and with the
    // account's loyalty level. Playing a stage counts the day for loyalty.
    const bonus = eventBonuses(this.now());
    await this.loyalty?.markPlayed(accountId);
    const loyaltyMultiplier = (await this.loyalty?.experienceMultiplier(accountId)) ?? 1;
    const baseExperience = runExperience(result.kills, danger, DANGER_RULES.experiencePerLevel);
    result = { ...result, experienceGained: Math.round(baseExperience * bonus.experienceMultiplier * loyaltyMultiplier) };
    const progress = await this.stages.recordRun(playerId, stageId, result);
    if (result.cleared) await this.stages.recordDanger(playerId, stageId, danger);
    const firstClear = result.cleared && progress.clears === 1;
    const runGems = await this.gems.rewardRun(playerId, stageId, result.cleared, firstClear, danger * DANGER_RULES.gemsPerLevel + bonus.clearGems);
    // Today's boss pays a bonus once a day, by the level the character entered with.
    const boss = (await this.dailyBoss?.recordRun(playerId, player.level, stageId, result.cleared)) ?? { gained: 0, balance: null };
    const gems = { gained: runGems.gained + boss.gained, balance: boss.balance ?? runGems.balance };
    await this.dailyTasks?.recordRun(accountId, playerId, result);
    const experience = await this.players.grantExperience(playerId, result.experienceGained);
    // Gold for the monsters the server counted; null while gold isn't wired (old tests).
    const gold = (await this.gold?.rewardRun(playerId, result.kills, danger)) ?? null;
    // Loot by the level of the stage, put in the bag kept on the server. Online,
    // the plan was rolled on entry so the game could show each drop.
    const earned = this.items
      ? await this.items.grantLoot(playerId, plan ?? (await this.items.rollLoot(stage)), result.kills, result.cleared)
      : null;
    return { progress, gems, gold, experience, dailyBossGems: boss.gained, events: bonus.events, loot: earned?.loot ?? [], lootLost: earned?.lootLost ?? 0, items: earned?.items ?? null };
  }

  /** What the coming hunt will drop; null while items aren't wired (old tests). */
  async planLoot(stageId: string): Promise<LootPlan | null> {
    return this.items ? this.items.rollLoot(await this.requireStage(stageId)) : null;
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
