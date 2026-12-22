import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import { DUEL_POINTS, rankStandings, type DuelHistoryEntry, type DuelRecord, type DuelRepository, type DuelStanding } from "./duel.repository.js";

/** Duels kept in memory, for tests. */
export class InMemoryDuelRepository implements DuelRepository, Snapshottable {
  readonly duels: Array<DuelRecord & { id: number }> = [];

  constructor(private readonly names: (playerId: number) => { name: string; level: number; vocation: string | null } =
    (id) => ({ name: `Personagem ${id}`, level: 1, vocation: null })) {}

  snapshot() {
    return snapshotOf(this.duels);
  }

  async insert(duel: DuelRecord) {
    const id = this.duels.length + 1;
    this.duels.push({ ...duel, id });
    return id;
  }

  async countSince(playerId: number, since: Date) {
    return this.duels.filter((d) => d.at >= since && (d.attackerId === playerId || d.defenderId === playerId)).length;
  }

  async countPairSince(a: number, b: number, since: Date) {
    return this.duels.filter((d) => d.at >= since &&
      ((d.attackerId === a && d.defenderId === b) || (d.attackerId === b && d.defenderId === a))).length;
  }

  async standings(from: Date, to: Date, limit: number) {
    const lines = new Map<number, DuelStanding>();
    const line = (id: number) => {
      let found = lines.get(id);
      if (!found) {
        found = { playerId: id, ...this.names(id), wins: 0, losses: 0, draws: 0, points: 0 };
        lines.set(id, found);
      }
      return found;
    };
    for (const d of this.duels) {
      if (d.at < from || d.at >= to) continue;
      const a = line(d.attackerId);
      const b = line(d.defenderId);
      if (d.winner === null) { a.draws++; b.draws++; }
      else if (d.winner === 1) { a.wins++; b.losses++; }
      else { b.wins++; a.losses++; }
    }
    for (const l of lines.values()) l.points = l.wins * DUEL_POINTS.win + l.draws * DUEL_POINTS.draw;
    return rankStandings([...lines.values()], limit);
  }

  async standingOf(playerId: number, from: Date, to: Date) {
    const all = await this.standings(from, to, Infinity);
    const index = all.findIndex((l) => l.playerId === playerId);
    return index < 0 ? null : { position: index + 1, standing: all[index]! };
  }

  async history(playerId: number, limit: number): Promise<DuelHistoryEntry[]> {
    return this.duels
      .filter((d) => d.attackerId === playerId || d.defenderId === playerId)
      .sort((x, y) => y.at.getTime() - x.at.getTime() || y.id - x.id)
      .slice(0, limit)
      .map((d) => {
        const mine = d.attackerId === playerId ? 1 : 2;
        const opponentId = mine === 1 ? d.defenderId : d.attackerId;
        return {
          id: d.id, at: d.at.toISOString(), opponentId, opponentName: this.names(opponentId).name,
          result: d.winner === null ? "draw" : d.winner === mine ? "win" : "loss",
        };
      });
  }
}
