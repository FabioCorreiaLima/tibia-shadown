import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import type { GameStateRepository } from "./game-state.repository.js";
import { sanitizeTalents } from "./talent-tree.js";

/** Largest save the API accepts, so one client can't tie up the server. */
export const MAX_STATE_BYTES = 256 * 1024;

/**
 * The save, in the shape the game reads. It is put together from the tables
 * each time: level, experience and vocation come from the character, never from
 * what a game once sent.
 */
export class GameStateService {
  constructor(
    private readonly states: GameStateRepository,
    private readonly players: PlayerService,
  ) {}

  async load(accountId: number, playerId: number) {
    const player = await this.players.getOwned(accountId, playerId);
    // Checked again on the way out: a character's level can also go down.
    const talents = sanitizeTalents(await this.states.talents(playerId), player.level);
    return { playerId, state: buildState(player, talents, await this.states.learnedSpells(playerId)) };
  }

  /** Keeps the talents of the save; everything else in it already lives on the server. */
  async save(accountId: number, playerId: number, state: Record<string, unknown>) {
    const player = await this.players.getOwned(accountId, playerId);
    if (Buffer.byteLength(JSON.stringify(state)) > MAX_STATE_BYTES) {
      throw new AppError("Save is too large", 413, "PAYLOAD_TOO_LARGE");
    }
    const spent = spentTalents(state, classOf(player));
    if (spent !== undefined) await this.states.saveTalents(playerId, sanitizeTalents(spent, player.level));
    return this.load(accountId, playerId);
  }
}

/** The game's name for the character's vocation. */
function classOf(player: Player): string {
  return (player.vocationName ?? "knight").toLowerCase();
}

function buildState(player: Player, talents: string[], spells: string[]) {
  const progress = { level: player.level, xp: player.experience };
  const className = classOf(player);
  return {
    player: {
      current_class: className,
      classes: { [className]: { ...progress, unlocked: true, unlocked_spells: spells, spent_talents: talents } },
      stats: progress,
    },
  };
}

/** The talents a save lists for this class; undefined when it says nothing about them. */
export function spentTalents(state: Record<string, unknown>, className: string): unknown {
  const player = isObject(state.player) ? state.player : state;
  const data = isObject(player.classes) ? player.classes[className] : undefined;
  return isObject(data) ? data.spent_talents : undefined;
}

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}
