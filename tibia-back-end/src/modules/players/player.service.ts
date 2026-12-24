import { applyExperience } from "../stages/run-experience.js";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, ForbiddenError, nameTaken, NotFoundError } from "../../shared/errors.js";
import { asPlayed } from "./gm.js";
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
  /** Accounts that already had more keep them; they only can't create another. */
  static readonly MAX_PLAYERS_PER_ACCOUNT = 6;

  /** Called when a character reaches another level; the online world listens. */
  onLevel: (playerId: number, level: number) => void = () => {};

  constructor(
    private readonly players: PlayerRepository,
    private readonly uow: UnitOfWork,
  ) {}

  async list(accountId: number): Promise<Player[]> {
    return (await this.players.listByAccount(accountId)).map(asPlayed);
  }

  /** Loads a character and checks that it belongs to the signed-in account. */
  async getOwned(accountId: number, playerId: number): Promise<Player> {
    return this.owned(accountId, await this.players.findById(playerId));
  }

  /** The same inside a change: other changes to this character wait until it ends. */
  async lockOwned(accountId: number, playerId: number): Promise<Player> {
    return this.owned(accountId, await this.players.findLocked(playerId));
  }

  private owned(accountId: number, player: Player | null): Player {
    const known = this.known(player);
    if (known.accountId !== accountId) throw new ForbiddenError("This character belongs to another account");
    return known;
  }

  async create(accountId: number, input: CreatePlayerInput): Promise<Player> {
    await this.checkNew(input);
    const id = await this.uow.run(async () => {
      // Locked, so two requests at once can't both take the last place.
      await this.players.lockAccount(accountId);
      const existing = await this.players.listByAccount(accountId);
      if (existing.length >= PlayerService.MAX_PLAYERS_PER_ACCOUNT) {
        throw new AppError(`An account can have at most ${PlayerService.MAX_PLAYERS_PER_ACCOUNT} characters`, 422, "LIMIT_REACHED");
      }
      return this.insert(accountId, input);
    });
    return this.load(id);
  }

  /** Checks a new character's name and vocation before anything is written. */
  async checkNew(input: CreatePlayerInput): Promise<void> {
    if (await this.players.nameExists(input.name)) throw nameTaken();
    if (!(await this.players.vocationExists(input.vocationId))) throw new NotFoundError("Vocation");
  }

  /** Writes a checked character inside a transaction the caller already opened. */
  async insert(accountId: number, input: CreatePlayerInput): Promise<number> {
    const id = await this.players.create(
      {
        accountId,
        name: input.name,
        vocationId: input.vocationId,
        sex: input.sex ?? 1,
        townId: input.townId ?? null,
        serverId: input.serverId ?? null,
      },
    );
    await this.players.createStarterRows(id);
    return id;
  }

  /** Loads a character without checking the account; for the server's own use. */
  async load(id: number): Promise<Player> {
    return this.known(await this.players.findById(id));
  }

  private known(player: Player | null): Player {
    if (!player) throw new NotFoundError("Player");
    return asPlayed(player);
  }

  async saveProgress(accountId: number, playerId: number, progress: PlayerProgress): Promise<Player> {
    const player = await this.getOwned(accountId, playerId);
    const health = progress.health ?? player.health;
    const healthMax = progress.healthMax ?? player.healthMax;
    const mana = progress.mana ?? player.mana;
    const manaMax = progress.manaMax ?? player.manaMax;
    if (health > healthMax || mana > manaMax) {
      throw new AppError("Health and mana can't be above their maximum", 422, "INVALID_PROGRESS");
    }
    // Growth (level, experience, gold, skills, maximum health and mana) only
    // comes from the server: raising them is refused, and a lower value is only an
    // old copy the game still had, so it is not written either.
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
    await this.players.updateProgress(playerId, { health: progress.health, mana: progress.mana, currentLocationId: progress.currentLocationId });
    return this.load(playerId);
  }

  /**
   * Gives a character experience the server worked out itself, such as from a
   * finished run. This is the one way level and experience go up.
   */
  async grantExperience(playerId: number, gained: number) {
    const amount = Math.max(0, Math.floor(gained));
    return this.uow.run(async () => {
      // Locked, so two rewards at once both count.
      const player = this.known(await this.players.findLocked(playerId));
      if (player.isGm) {
        // Tests don't grow the character, so they don't climb the ranking either.
        return { gained: amount, level: player.level, experience: player.experience, levelsGained: 0 };
      }
      const next = applyExperience(player.level, player.experience, amount);
      if (amount > 0) await this.players.updateProgress(playerId, { level: next.level, experience: next.experience });
      // Whoever is online hears of it only once it is saved.
      if (next.levelsGained > 0) this.uow.afterwards(() => this.onLevel(playerId, next.level));
      return { gained: amount, ...next };
    });
  }

  /** Makes other changes to this character wait until the current unit of work ends. */
  lock(playerId: number) {
    return this.players.lock(playerId);
  }
}
