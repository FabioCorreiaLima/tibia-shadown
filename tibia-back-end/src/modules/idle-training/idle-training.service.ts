import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { StageRepository } from "../stages/stage.repository.js";
import type { StaminaService } from "../stamina/stamina.service.js";
import type { IdleTrainingRepository } from "./idle-training.repository.js";

/**
 * Idle training: the character stays at the town's training camp while the
 * player is away and earns a little experience by the hour. It is much slower
 * than hunting, stops counting after a while and blocks hunting until it ends.
 */
export const IDLE_TRAINING_RULES = {
  experiencePerHour: 6,
  maxHours: 12,
  /** Ending sooner than this gives nothing. */
  minMinutes: 10,
} as const;

export function idleExperience(elapsedMs: number): number {
  const seconds = Math.max(0, Math.floor(elapsedMs / 1000));
  if (seconds < IDLE_TRAINING_RULES.minMinutes * 60) return 0;
  const counted = Math.min(seconds, IDLE_TRAINING_RULES.maxHours * 3600);
  return Math.floor((counted / 3600) * IDLE_TRAINING_RULES.experiencePerHour);
}

export class IdleTrainingService {
  constructor(
    private readonly sessions: IdleTrainingRepository,
    private readonly players: PlayerService,
    private readonly runs: Pick<StageRepository, "dropRuns">,
    private readonly stamina: StaminaService,
    /** Ending the training and giving its experience are one transaction. */
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
  ) {}

  /** Whether the character is training, for rules elsewhere (no hunting meanwhile). */
  async isTraining(playerId: number) {
    return (await this.sessions.find(playerId)) !== null;
  }

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.describe(await this.sessions.find(playerId));
  }

  async start(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const startedAt = new Date(this.now());
    const stamina = await this.uow.run(async () => {
      await this.players.lock(playerId);
      if (!(await this.sessions.start(playerId, startedAt))) {
        throw new AppError("This character is already training", 409, "TRAINING_ACTIVE");
      }
      // A hunt left open would count at the same time as the training.
      await this.runs.dropRuns(playerId);
      return this.stamina.spend(accountId, playerId, "training");
    });
    return { ...this.describe(startedAt), stamina };
  }

  /** Ends training and gives the experience it earned. */
  async claim(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.uow.run(async () => {
      const startedAt = await this.sessions.finish(playerId);
      if (!startedAt) throw new AppError("This character is not training", 409, "TRAINING_NOT_ACTIVE");
      const elapsedMs = this.now() - startedAt.getTime();
      const experience = await this.players.grantExperience(playerId, idleExperience(elapsedMs));
      return { elapsedSeconds: Math.max(0, Math.floor(elapsedMs / 1000)), experience };
    });
  }

  private describe(startedAt: Date | null) {
    if (!startedAt) return { rules: IDLE_TRAINING_RULES, training: false, startedAt: null, elapsedSeconds: 0, experienceReady: 0 };
    const elapsedMs = this.now() - startedAt.getTime();
    return {
      rules: IDLE_TRAINING_RULES,
      training: true,
      startedAt: startedAt.toISOString(),
      elapsedSeconds: Math.max(0, Math.floor(elapsedMs / 1000)),
      experienceReady: idleExperience(elapsedMs),
    };
  }
}
