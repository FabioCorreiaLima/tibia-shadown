import type { Transaction } from "../../database/unit-of-work.js";
import type { NewPlayer, Player, PlayerProgress } from "./player.types.js";

/** Storage contract for characters (home_player plus the rows a new one needs). */
export interface PlayerRepository {
  listByAccount(accountId: number): Promise<Player[]>;
  findById(id: number): Promise<Player | null>;
  nameExists(name: string): Promise<boolean>;
  vocationExists(vocationId: number): Promise<boolean>;
  create(player: NewPlayer, tx: Transaction): Promise<number>;
  /** Gives a new character its empty bag (home_inventory) and gear (home_equipment). */
  createStarterRows(playerId: number, tx: Transaction): Promise<void>;
  updateProgress(id: number, progress: PlayerProgress): Promise<void>;
}
