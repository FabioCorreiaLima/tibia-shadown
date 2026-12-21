import type { GameStateRepository } from "./game-state.repository.js";

/** In-memory version for tests. */
export class InMemoryGameStateRepository implements GameStateRepository {
  readonly taken = new Map<number, string[]>();
  readonly spells = new Map<number, string[]>();

  async talents(playerId: number): Promise<string[]> {
    return [...(this.taken.get(playerId) ?? [])];
  }

  async saveTalents(playerId: number, talents: string[]): Promise<void> {
    this.taken.set(playerId, [...talents]);
  }

  async learnedSpells(playerId: number): Promise<string[]> {
    return [...(this.spells.get(playerId) ?? [])];
  }
}
