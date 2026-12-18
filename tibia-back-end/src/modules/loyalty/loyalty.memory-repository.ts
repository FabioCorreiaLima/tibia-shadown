import type { LoyaltyRepository } from "./loyalty.repository.js";

export class InMemoryLoyaltyRepository implements LoyaltyRepository {
  readonly days = new Map<number, Set<string>>();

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
