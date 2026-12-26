import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import { DAY_MS } from "../../shared/game-day.js";
import type { VipRepository } from "./vip.repository.js";

/** In-memory version for tests. `accountOf` says whose VIP a character has. */
export class InMemoryVipRepository implements VipRepository, Snapshottable {
  private readonly until = new Map<number, Date>();

  constructor(private readonly accountOf: (playerId: number) => number) {}

  snapshot() {
    return snapshotOf(this.until);
  }

  async untilOf(playerId: number) {
    return this.until.get(this.accountOf(playerId)) ?? null;
  }

  async extend(playerId: number, days: number, now: Date) {
    const from = Math.max(now.getTime(), (await this.untilOf(playerId))?.getTime() ?? 0);
    const until = new Date(from + days * DAY_MS);
    this.until.set(this.accountOf(playerId), until);
    return until;
  }
}
