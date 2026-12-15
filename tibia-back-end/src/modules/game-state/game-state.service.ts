import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { GameState, GameStateRepository } from "./game-state.repository.js";

/** Largest save the API accepts, so one client can't fill the database. */
export const MAX_STATE_BYTES = 256 * 1024;

export class GameStateService {
  constructor(
    private readonly states: GameStateRepository,
    private readonly players: PlayerService,
  ) {}

  async load(accountId: number, playerId: number): Promise<GameState | null> {
    await this.players.getOwned(accountId, playerId);
    return this.states.find(playerId);
  }

  async save(accountId: number, playerId: number, state: Record<string, unknown>): Promise<GameState> {
    await this.players.getOwned(accountId, playerId);
    if (Buffer.byteLength(JSON.stringify(state)) > MAX_STATE_BYTES) {
      throw new AppError("Save is too large", 413, "PAYLOAD_TOO_LARGE");
    }
    return this.states.save(playerId, state);
  }
}
