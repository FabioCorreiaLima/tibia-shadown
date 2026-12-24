import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import { GOLD_RULES, type GoldService } from "../gold/gold.service.js";
import type { Rarity } from "../inventory/item-quality.js";
import type { LootService } from "../inventory/loot.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { assertUnlocked } from "../players/unlock-rules.js";
import { EXPERIENCE_RULES, stageShare } from "../stages/run-experience.js";
import type { Stage, StageRepository } from "../stages/stage.repository.js";
import type { StageCatalog } from "../stages/stage-catalog.js";
import type { StageService } from "../stages/stage.service.js";
import type { StaminaService } from "../stamina/stamina.service.js";
import type { WearService } from "../wear/wear.service.js";
import type { IdleTrainingRepository, OfflineSession } from "./idle-training.repository.js";

/**
 * Offline time: the character leaves the town to train at the camp or to hunt
 * in a stage and earns by the hour, with the game open or closed. Training pays
 * experience only; hunting also pays gold and what the monsters drop, more in
 * the harder stages. Both are much slower than playing, stop counting after a
 * while and keep the character away from everything else until they end.
 */
const IDLE_TRAINING_RULES = {
  /** Ending sooner than this gives nothing. */
  minMinutes: 10,
  training: { experiencePerHour: 6, maxHours: 12 },
  hunt: {
    maxHours: 8,
    killsPerHour: 20,
    experiencePerKill: EXPERIENCE_RULES.experiencePerKill,
    goldPerKill: GOLD_RULES.perKill,
    /** The best rarity a piece can have, by the level of the stage. */
    bestRarity: [[1, "uncommon"], [20, "rare"], [50, "epic"], [100, "legendary"]] satisfies readonly (readonly [number, Rarity])[],
  },
} as const;

/** What an hour pays and how long it counts. The game counts on with these numbers. */
interface OfflinePace {
  experiencePerHour: number;
  goldPerHour: number;
  killsPerHour: number;
  maxHours: number;
  minMinutes: number;
}

/** The pace of a hunt in a stage of this level or, with null, of the training. */
export function paceOf(stageLevel: number | null): OfflinePace {
  const { training, hunt, minMinutes } = IDLE_TRAINING_RULES;
  if (stageLevel === null) return { ...training, goldPerHour: 0, killsPerHour: 0, minMinutes };
  const share = stageShare(stageLevel);
  return {
    experiencePerHour: hunt.killsPerHour * hunt.experiencePerKill * share,
    goldPerHour: hunt.killsPerHour * hunt.goldPerKill * share,
    killsPerHour: hunt.killsPerHour,
    maxHours: hunt.maxHours,
    minMinutes,
  };
}

/** What this long away earned: nothing before the minimum, no more after the cap. */
export function gainsOf(elapsedMs: number, pace: OfflinePace) {
  const seconds = Math.min(Math.max(0, Math.floor(elapsedMs / 1000)), pace.maxHours * 3600);
  const hours = seconds < pace.minMinutes * 60 ? 0 : seconds / 3600;
  return {
    experience: Math.floor(hours * pace.experiencePerHour),
    gold: Math.floor(hours * pace.goldPerHour),
    kills: Math.floor(hours * pace.killsPerHour),
  };
}

export function bestRarityAt(stageLevel: number): Rarity {
  return IDLE_TRAINING_RULES.hunt.bestRarity.findLast(([from]) => from <= Math.max(1, stageLevel))![1];
}

interface IdleTrainingDeps {
  sessions: IdleTrainingRepository;
  players: PlayerService;
  runs: Pick<StageRepository, "dropRuns">;
  stages: Pick<StageService, "assertCanEnter">;
  catalog: Pick<StageCatalog, "find">;
  stamina: StaminaService;
  gold: GoldService;
  items: PlayerItemsService;
  loot: LootService;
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
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number) {
    return this.describe(await this.deps.sessions.find(playerId));
  }

  /** Leaves to train or, with a stage, to hunt there at normal danger. */
  async start(accountId: number, playerId: number, stageId: string | null = null) {
    const { players, stages, sessions, runs, uow } = this.deps;
    const player = await players.getOwned(accountId, playerId);
    if (stageId !== null) {
      assertUnlocked(player, "offlineHunt");
      await stages.assertCanEnter(accountId, playerId, stageId);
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
    const { players, sessions, uow } = this.deps;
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
        ...(stage && gains.kills > 0 && (await this.payHunt(playerId, stage, session.startedAt, gains))),
      };
    });
    this.onChange(playerId, false);
    return paid;
  }

  /** The gold and the drops of a hunt. No boss, no bonus of the day and no place in the ranking. */
  private async payHunt(playerId: number, stage: Stage, startedAt: Date, { gold, kills }: { gold: number; kills: number }) {
    const plan = await this.deps.loot.rollLoot(stage, 0, bestRarityAt(stage.levelRequired));
    const balance = await this.deps.gold.grant(playerId, gold, "stage_run", `offline:${startedAt.getTime()}`);
    const earned = await this.deps.items.grantLoot(playerId, plan, kills, false);
    return { gold: { gained: gold, balance }, ...earned, gear: await this.deps.wear.spendUse(playerId, earned.items.equipment) };
  }

  /** The stage of the hunt; null while training. */
  private async stageOf(session: OfflineSession | null): Promise<Stage | null> {
    if (!session || session.stageId === null) return null;
    return this.deps.catalog.find(session.stageId);
  }

  private async describe(session: OfflineSession | null) {
    const elapsedMs = session ? this.now() - session.startedAt.getTime() : 0;
    const pace = paceOf((await this.stageOf(session))?.levelRequired ?? null);
    const { experience, gold } = gainsOf(elapsedMs, pace);
    return {
      rules: pace,
      training: session !== null,
      stageId: session?.stageId ?? null,
      startedAt: session?.startedAt.toISOString() ?? null,
      elapsedSeconds: Math.max(0, Math.floor(elapsedMs / 1000)),
      experienceReady: experience,
      goldReady: gold,
    };
  }
}
