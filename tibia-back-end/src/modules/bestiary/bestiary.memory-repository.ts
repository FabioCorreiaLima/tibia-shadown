import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { BestiaryMonster, BestiaryRepository, MonsterKills } from "./bestiary.repository.js";

/** In-memory version for tests. */
export class InMemoryBestiaryRepository implements BestiaryRepository, Snapshottable {
  /** By character and monster: "1:skeleton". */
  private readonly rows = new Map<string, MonsterKills>();

  constructor(private readonly known: BestiaryMonster[]) {}

  snapshot() {
    return snapshotOf(this.rows);
  }

  async monsters() {
    return this.known;
  }

  async kills(playerId: number) {
    return [...this.rows].filter(([id]) => id.startsWith(`${playerId}:`)).map(([, row]) => ({ ...row }));
  }

  async add(playerId: number, kills: ReadonlyMap<string, number>) {
    return [...kills].map(([key, more]) => {
      const row = this.rows.get(`${playerId}:${key}`) ?? { key, kills: 0, claimed: 0 };
      row.kills += more;
      this.rows.set(`${playerId}:${key}`, row);
      return { ...row };
    });
  }

  async claim(playerId: number, key: string, claimed: number) {
    const row = this.rows.get(`${playerId}:${key}`);
    if (!row || row.claimed >= claimed) return false;
    row.claimed = claimed;
    return true;
  }
}
