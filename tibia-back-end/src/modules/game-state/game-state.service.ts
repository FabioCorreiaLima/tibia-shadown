import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { GameState, GameStateRepository } from "./game-state.repository.js";
import { sanitizeTalents } from "./talent-tree.js";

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
    const player = await this.players.getOwned(accountId, playerId);
    if (Buffer.byteLength(JSON.stringify(state)) > MAX_STATE_BYTES) {
      throw new AppError("Save is too large", 413, "PAYLOAD_TOO_LARGE");
    }
    return this.states.save(playerId, withoutItems(cleanTalents(state, player.level)));
  }
}

/**
 * The bag, the gear and the gold live in their own tables now, so a save no
 * longer keeps a copy of them that could disagree with the server's.
 */
export function withoutItems(state: Record<string, unknown>): Record<string, unknown> {
  const player = state.player;
  if (!isObject(player) || !("inventory" in player)) return state;
  const { inventory: _dropped, ...rest } = player;
  return { ...state, player: rest };
}

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/**
 * Talents are checked against the tree and the character's level on the
 * server, so a save can't hold a talent without its parent or more talents
 * than the level pays for. Anything that doesn't fit is dropped, not refused.
 */
export function cleanTalents(state: Record<string, unknown>, level: number): Record<string, unknown> {
  const player = state.player;
  const classes = isObject(player) ? player.classes : state.classes;
  if (!isObject(classes)) return state;
  for (const data of Object.values(classes)) {
    if (isObject(data) && "spent_talents" in data) {
      data.spent_talents = sanitizeTalents(data.spent_talents, level);
    }
  }
  return state;
}
