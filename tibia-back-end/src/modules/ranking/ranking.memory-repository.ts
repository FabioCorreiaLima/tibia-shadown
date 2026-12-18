import type { Player } from "../players/player.types.js";
import type { LevelRange, RankingRepository } from "./ranking.repository.js";

/** In-memory version for tests, over the same list the player repository keeps. */
export class InMemoryRankingRepository implements RankingRepository {
  constructor(private readonly players: () => Player[]) {}

  private ranked(range: LevelRange) {
    return this.players()
      .filter((p) => p.level >= range.min && (range.max === null || p.level <= range.max))
      .sort((a, b) => b.level - a.level || b.experience - a.experience || a.id - b.id);
  }

  async list(range: LevelRange, limit: number, offset: number) {
    const all = this.ranked(range);
    const items = all.slice(offset, offset + limit).map((p, i) => ({
      position: offset + i + 1, playerId: p.id, name: p.name, level: p.level, vocation: p.vocationName,
    }));
    return { items, total: all.length };
  }

  async positionOf(playerId: number, range: LevelRange) {
    const index = this.ranked(range).findIndex((p) => p.id === playerId);
    return index < 0 ? null : index + 1;
  }
}
