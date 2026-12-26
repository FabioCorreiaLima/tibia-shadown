import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { BestiaryMonster, BestiaryRepository } from "./bestiary.repository.js";

/** In-memory version for tests. */
export class InMemoryBestiaryRepository implements BestiaryRepository, Snapshottable {
  /** By character and monster: "1:skeleton". */
  private readonly rows = new Map<string, number>();

  /** `paid` counts the prizes already paid for a monster. */
  constructor(private readonly known: BestiaryMonster[], private readonly paid: (playerId: number, key: string) => Promise<number>) {}

  snapshot() {
    return snapshotOf(this.rows);
  }

  async monsters() {
    return this.known;
  }

  async kills(playerId: number) {
    const own = [...this.rows].filter(([id]) => id.startsWith(`${playerId}:`));
    return Promise.all(own.map(async ([id, kills]) => {
      const key = id.slice(id.indexOf(":") + 1);
      return { key, kills, claimed: await this.paid(playerId, key) };
    }));
  }

  async add(playerId: number, more: ReadonlyMap<string, number>) {
    return [...more].map(([key, amount]) => {
      const kills = (this.rows.get(`${playerId}:${key}`) ?? 0) + amount;
      this.rows.set(`${playerId}:${key}`, kills);
      return { key, kills };
    });
  }
}
