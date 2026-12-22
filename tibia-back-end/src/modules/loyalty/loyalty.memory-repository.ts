import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { LoyaltyRepository } from "./loyalty.repository.js";

export class InMemoryLoyaltyRepository implements LoyaltyRepository, Snapshottable {
  readonly days = new Map<number, Set<string>>();

  snapshot() {
    return snapshotOf(this.days);
  }

  async markDay(accountId: number, day: string) {
    const set = this.days.get(accountId) ?? new Set<string>();
    set.add(day);
    this.days.set(accountId, set);
  }

  async countDays(accountId: number) {
    return this.days.get(accountId)?.size ?? 0;
  }

  async hasDay(accountId: number, day: string) {
    return this.days.get(accountId)?.has(day) ?? false;
  }
}
