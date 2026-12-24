import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import { GOLD_RULES, type GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { EXPERIENCE_RULES, runExperience } from "../stages/run-experience.js";
import type { StageRepository } from "../stages/stage.repository.js";
import type { StageService } from "../stages/stage.service.js";
import type { StaminaService } from "../stamina/stamina.service.js";
import type { WearService } from "../wear/wear.service.js";
import type { IdleTrainingRepository, OfflineSession } from "./idle-training.repository.js";

/**
 * Offline time: the character leaves the town to train at the camp or to hunt
 * in a stage and earns by the hour, with the game open or closed. Training pays
 * experience only; hunting pays less of it, plus gold and what the monsters of
 * the stage drop. Both are much slower than playing, stop counting after a
 * while and keep the character away from everything else until they end.
 */
export const IDLE_TRAINING_RULES = {
  experiencePerHour: 6,
  /** Twelve hours of this are about one hunt played by hand, without its boss. */
  killsPerHour: 10,
  experiencePerKill: EXPERIENCE_RULES.experiencePerKill,
  goldPerKill: GOLD_RULES.perKill,
  maxHours: 12,
  /** Ending sooner than this gives nothing. */
  minMinutes: 10,
} as const;

/** Whole units earned at this pace: nothing before the minimum, no more after the cap. */
function earned(elapsedMs: number, perHour: number): number {
  const seconds = Math.max(0, Math.floor(elapsedMs / 1000));
  if (seconds < IDLE_TRAINING_RULES.minMinutes * 60) return 0;
  const counted = Math.min(seconds, IDLE_TRAINING_RULES.maxHours * 3600);
  return Math.floor((counted / 3600) * perHour);
}

export const idleExperience = (elapsedMs: number) => earned(elapsedMs, IDLE_TRAINING_RULES.experiencePerHour);
export const idleKills = (elapsedMs: number) => earned(elapsedMs, IDLE_TRAINING_RULES.killsPerHour);
const huntExperience = (kills: number) => runExperience(kills, 0, 0);

export interface IdleTrainingDeps {
  sessions: IdleTrainingRepository;
  players: PlayerService;
  runs: Pick<StageRepository, "dropRuns">;
  stages: Pick<StageService, "assertCanEnter" | "list">;
  stamina: StaminaService;
  gold: GoldService;
  items: PlayerItemsService;
  wear: WearService;
  /** Ending the session and paying for it are one transaction. */
  uow: UnitOfWork;
  now?: () => number;
}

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
    return this.describe(await this.deps.sessions.find(playerId));
  }

  /** Leaves to train or, with a stage, to hunt there at normal danger. */
  async start(accountId: number, playerId: number, stageId: string | null = null) {
    const { players, stages, sessions, runs, uow } = this.deps;
    await players.getOwned(accountId, playerId);
    if (stageId !== null) await stages.assertCanEnter(accountId, playerId, stageId);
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
    return { ...this.describe(session), stamina };
  }

  /** Ends the session and gives what it earned. */
  async claim(accountId: number, playerId: number) {
    const { players, sessions, uow } = this.deps;
    await players.getOwned(accountId, playerId);
    const paid = await uow.run(async () => {
      await players.lock(playerId);
      const session = await sessions.finish(playerId);
      if (!session) throw new AppError("This character is not training", 409, "TRAINING_NOT_ACTIVE");
      const elapsedMs = this.now() - session.startedAt.getTime();
      return {
        stageId: session.stageId,
        elapsedSeconds: Math.max(0, Math.floor(elapsedMs / 1000)),
        ...(session.stageId === null
          ? { experience: await players.grantExperience(playerId, idleExperience(elapsedMs)) }
          : await this.payHunt(playerId, session.stageId, session.startedAt, idleKills(elapsedMs))),
      };
    });
    this.onChange(playerId, false);
    return paid;
  }

  /** Pays the monsters of the hunt as a stage does, without the boss, the day's bonuses or a place in the ranking. */
  private async payHunt(playerId: number, stageId: string, startedAt: Date, kills: number) {
    const { players, stages, gold, items, wear } = this.deps;
    const experience = await players.grantExperience(playerId, huntExperience(kills));
    if (kills === 0) return { kills, experience };
    const stage = (await stages.list()).find((s) => s.id === stageId);
    const plan = stage ? await items.rollLoot(stage) : { drops: [], boss: [] };
    return {
      kills,
      experience,
      gold: await gold.rewardRun(playerId, `offline-${startedAt.getTime()}`, kills, 0),
      ...(await items.grantLoot(playerId, plan, kills, false)),
      gear: await wear.spendUse(playerId),
    };
  }

  private describe(session: OfflineSession | null) {
    const elapsedMs = session ? this.now() - session.startedAt.getTime() : 0;
    const stageId = session?.stageId ?? null;
    const kills = stageId === null ? 0 : idleKills(elapsedMs);
    return {
      rules: IDLE_TRAINING_RULES,
      training: session !== null,
      stageId,
      startedAt: session?.startedAt.toISOString() ?? null,
      elapsedSeconds: Math.max(0, Math.floor(elapsedMs / 1000)),
      experienceReady: stageId === null ? idleExperience(elapsedMs) : huntExperience(kills),
      goldReady: kills * GOLD_RULES.perKill,
    };
  }
}
