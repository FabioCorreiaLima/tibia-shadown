import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { Player } from "../players/player.types.js";
import type { Skill } from "./skill-rules.js";
import type { SkillRepository } from "./skill.repository.js";

/** In-memory version for tests. */
export class InMemorySkillRepository implements SkillRepository, Snapshottable {
  private readonly rows = new Map<number, number>();

  /** `players` is the list of the in-memory player repository, where the skills are. */
  constructor(private readonly players: Player[]) {}

  snapshot() {
    return snapshotOf(this.rows);
  }

  async points(playerId: number) {
    return this.rows.get(playerId) ?? 0;
  }

  async add(playerId: number, amount: number) {
    const points = (this.rows.get(playerId) ?? 0) + amount;
    this.rows.set(playerId, points);
    return points;
  }

  async train(playerId: number, skill: Skill, value: number, cost: number) {
    const points = this.rows.get(playerId) ?? 0;
    const player = this.players.find((p) => p.id === playerId);
    if (!player || points < cost) return false;
    this.rows.set(playerId, points - cost);
    player[skill === "attack" ? "skillAttack" : "skillDefense"] = value;
    return true;
  }
}
