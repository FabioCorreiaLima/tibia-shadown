import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { IdleTrainingRepository } from "./idle-training.repository.js";

export class InMemoryIdleTrainingRepository implements IdleTrainingRepository, Snapshottable {
  private readonly sessions = new Map<number, Date>();

  snapshot() {
    return snapshotOf(this.sessions);
  }

  async find(playerId: number) {
    return this.sessions.get(playerId) ?? null;
  }

  async start(playerId: number, startedAt: Date) {
    if (this.sessions.has(playerId)) return false;
    this.sessions.set(playerId, startedAt);
    return true;
  }

  async finish(playerId: number) {
    const startedAt = this.sessions.get(playerId) ?? null;
    this.sessions.delete(playerId);
    return startedAt;
  }
}
