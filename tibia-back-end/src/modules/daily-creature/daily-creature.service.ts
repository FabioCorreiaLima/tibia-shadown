import { createHash } from "node:crypto";
import { gameDay, nextGameDay } from "../../shared/game-day.js";
import type { DailyCreatureRepository } from "./daily-creature.repository.js";

/** One kind of monster a day, the same for every player, that leaves more experience. */
export class DailyCreatureService {
  constructor(
    private readonly creatures: DailyCreatureRepository,
    private readonly now: () => number = Date.now,
  ) {}

  async today() {
    const day = gameDay(this.now());
    const list = await this.creatures.list();
    const resetsAt = nextGameDay(this.now()).toISOString();
    if (list.length === 0) return { day, resetsAt, creature: null };
    // Ordered by a hash of the day, so every server picks the same one and it changes daily.
    const ranked = list
      .map((c) => ({ c, rank: createHash("sha256").update(`${day}:${c.family}`).digest("hex") }))
      .sort((a, b) => a.rank.localeCompare(b.rank));
    return { day, resetsAt, creature: ranked[0]!.c };
  }
}
