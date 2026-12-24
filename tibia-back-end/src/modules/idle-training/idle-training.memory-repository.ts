import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { IdleTrainingRepository, OfflineSession } from "./idle-training.repository.js";

export class InMemoryIdleTrainingRepository implements IdleTrainingRepository, Snapshottable {
  private readonly sessions = new Map<number, OfflineSession>();

  snapshot() {
    return snapshotOf(this.sessions);
  }

  async find(playerId: number) {
    return this.sessions.get(playerId) ?? null;
  }

  async start(playerId: number, session: OfflineSession) {
    if (this.sessions.has(playerId)) return false;
    this.sessions.set(playerId, session);
    return true;
  }

  async finish(playerId: number) {
    const session = this.sessions.get(playerId) ?? null;
    this.sessions.delete(playerId);
    return session;
  }
}
