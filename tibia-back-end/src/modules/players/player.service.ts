import { applyExperience } from "../stages/run-experience.js";
import type { Transaction, UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, ConflictError, ForbiddenError, NotFoundError } from "../../shared/errors.js";
import { asGm, type GmList } from "./gm.js";
import type { PlayerRepository } from "./player.repository.js";
import type { Player, PlayerProgress } from "./player.types.js";

export interface CreatePlayerInput {
  name: string;
  vocationId: number;
  sex?: number;
  townId?: number | null;
  serverId?: number | null;
}

/** Character rules: who owns what, valid names, what a new one gets. */
export class PlayerService {
  static readonly MAX_PLAYERS_PER_ACCOUNT = 10;

  constructor(
    private readonly players: PlayerRepository,
    private readonly uow: UnitOfWork,
    private readonly gms?: GmList,
  ) {}

  async list(accountId: number): Promise<Player[]> {
    const players = await this.players.listByAccount(accountId);
    return (await this.gms?.isGm(accountId)) ? players.map(asGm) : players;
  }

  /** A GM's character is handed out at the GM's level; the others as they are. */
  private async view(player: Player): Promise<Player> {
    return (await this.gms?.isGm(player.accountId)) ? asGm(player) : player;
  }

  /** Loads a character and checks that it belongs to the signed-in account. */
  async getOwned(accountId: number, playerId: number): Promise<Player> {
    const player = await this.players.findById(playerId);
    if (!player) throw new NotFoundError("Player");
    if (player.accountId !== accountId) throw new ForbiddenError("This character belongs to another account");
    return this.view(player);
  }

  async create(accountId: number, input: CreatePlayerInput): Promise<Player> {
    const existing = await this.players.listByAccount(accountId);
    if (existing.length >= PlayerService.MAX_PLAYERS_PER_ACCOUNT) {
      throw new AppError(`An account can have at most ${PlayerService.MAX_PLAYERS_PER_ACCOUNT} characters`, 422, "LIMIT_REACHED");
    }
    await this.checkNew(input);
    const id = await this.uow.run((tx) => this.insert(accountId, input, tx));
    return this.loadCreated(id);
  }

  /** Checks a new character's name and vocation before anything is written. */
  async checkNew(input: CreatePlayerInput): Promise<void> {
    if (await this.players.nameExists(input.name)) throw new ConflictError("This name is already taken");
    if (!(await this.players.vocationExists(input.vocationId))) throw new NotFoundError("Vocation");
  }

  /** Writes a checked character inside a transaction the caller already opened. */
  async insert(accountId: number, input: CreatePlayerInput, tx: Transaction): Promise<number> {
    const id = await this.players.create(
      {
        accountId,
        name: input.name,
        vocationId: input.vocationId,
        sex: input.sex ?? 1,
        townId: input.townId ?? null,
        serverId: input.serverId ?? null,
      },
      tx,
    );
    await this.players.createStarterRows(id, tx);
    return id;
  }

  /** Loads a character right after it was created. */
  async loadCreated(id: number): Promise<Player> {
    const player = await this.players.findById(id);
    if (!player) throw new NotFoundError("Player");
    return this.view(player);
  }

  async saveProgress(accountId: number, playerId: number, progress: PlayerProgress): Promise<Player> {
    const player = await this.getOwned(accountId, playerId);
    // A GM's level is only lent: it never reaches the character's row.
    if (player.isGm) progress = { ...progress, level: undefined, experience: undefined };
    const health = progress.health ?? player.health;
    const healthMax = progress.healthMax ?? player.healthMax;
    const mana = progress.mana ?? player.mana;
    const manaMax = progress.manaMax ?? player.manaMax;
    if (health > healthMax || mana > manaMax) {
      throw new AppError("Health and mana can't be above their maximum", 422, "INVALID_PROGRESS");
    }
    if (progress.level !== undefined && progress.level < player.level - 1) {
      throw new AppError("Level can drop by at most one per save", 422, "INVALID_PROGRESS");
    }
    // Growth (level, experience, gold, skills, maximum health and mana) only
    // comes from the server, so the game may keep or lower these, never raise them.
    const granted = [
      ["level", player.level], ["experience", player.experience], ["balance", player.balance],
      ["magicLevel", player.magicLevel], ["skillAttack", player.skillAttack],
      ["skillDefense", player.skillDefense], ["healthMax", player.healthMax], ["manaMax", player.manaMax],
    ] as const;
    for (const [field, current] of granted) {
      const next = progress[field];
      if (next !== undefined && next > current) {
        throw new AppError(`${field} can only be raised by the server`, 422, "GRANTED_BY_SERVER");
      }
    }
    await this.players.updateProgress(playerId, progress);
    return this.loadCreated(playerId);
  }

  /**
   * Gives a character experience the server worked out itself, such as from a
   * finished run. This is the one way level and experience go up.
   */
  async grantExperience(playerId: number, gained: number) {
    const player = await this.loadCreated(playerId);
    if (player.isGm) {
      // Tests don't grow the character, so they don't climb the ranking either.
      return { gained: Math.max(0, Math.floor(gained)), level: player.level, experience: player.experience, levelsGained: 0 };
    }
    const next = applyExperience(player.level, player.experience, gained);
    if (gained > 0) await this.players.updateProgress(playerId, { level: next.level, experience: next.experience });
    return { gained: Math.max(0, Math.floor(gained)), ...next };
  }
}
