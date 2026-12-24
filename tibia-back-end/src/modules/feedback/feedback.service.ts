import { AppError } from "../../shared/errors.js";
import { DAY_MS } from "../../shared/game-day.js";
import type { PlayerService } from "../players/player.service.js";
import type { FeedbackKind, FeedbackRepository } from "./feedback.repository.js";

export const FEEDBACK_RULES = { shortest: 5, longest: 1000, mostPerDay: 10 } as const;

/** Suggestions, problems and praise the players send from inside the game. */
export class FeedbackService {
  constructor(
    private readonly feedback: FeedbackRepository,
    private readonly players: PlayerService,
    private readonly now: () => number = Date.now,
  ) {}

  async send(accountId: number, playerId: number, kind: FeedbackKind, message: string) {
    await this.players.getOwned(accountId, playerId);
    const now = this.now();
    if (await this.feedback.countSince(playerId, new Date(now - DAY_MS)) >= FEEDBACK_RULES.mostPerDay) {
      throw new AppError("Too many messages today", 429, "FEEDBACK_LIMIT");
    }
    await this.feedback.add(playerId, kind, message, new Date(now));
    return { sent: true };
  }
}
