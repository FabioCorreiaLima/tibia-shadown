/** The game's own save (classes, talents, bag, gold) as one JSON per character. */
export interface GameState {
  playerId: number;
  state: Record<string, unknown>;
  updatedAt: Date;
}

/** Storage contract for game_player_state. */
export interface GameStateRepository {
  find(playerId: number): Promise<GameState | null>;
  save(playerId: number, state: Record<string, unknown>): Promise<GameState>;
}
