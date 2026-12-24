import type { NewPlayer, Player, PlayerProgress } from "./player.types.js";

/** Storage contract for characters (home_player plus the rows a new one needs). */
export interface PlayerRepository {
  listByAccount(accountId: number): Promise<Player[]>;
  findById(id: number): Promise<Player | null>;
  /** Makes other changes to this character wait until the current unit of work ends. */
  lock(playerId: number): Promise<void>;
  /** Locks the character and reads it as the change before this one left it, in one trip. */
  findLocked(id: number): Promise<Player | null>;
  /** The same for an account, for changes that count its characters. */
  lockAccount(accountId: number): Promise<void>;
  nameExists(name: string): Promise<boolean>;
  vocationExists(vocationId: number): Promise<boolean>;
  create(player: NewPlayer): Promise<number>;
  /** Gives a new character its empty bag (home_inventory) and gear (home_equipment). */
  createStarterRows(playerId: number): Promise<void>;
  updateProgress(id: number, progress: PlayerProgress): Promise<void>;
}
