import type { GameState, GameStateRepository } from "./game-state.repository.js";

/** In-memory version for tests. */
export class InMemoryGameStateRepository implements GameStateRepository {
  readonly states = new Map<number, GameState>();

  async find(playerId: number): Promise<GameState | null> {
    return this.states.get(playerId) ?? null;
  }

  async save(playerId: number, state: Record<string, unknown>): Promise<GameState> {
    const saved = { playerId, state, updatedAt: new Date() };
    this.states.set(playerId, saved);
    return saved;
  }
}
