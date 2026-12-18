import { NEW_PLAYER_DEFAULTS } from "./player.defaults.js";
import type { PlayerRepository } from "./player.repository.js";
import type { NewPlayer, Player, PlayerProgress } from "./player.types.js";

/** In-memory version for tests. */
export class InMemoryPlayerRepository implements PlayerRepository {
  readonly players: Player[] = [];
  readonly starterRowsFor: number[] = [];
  private nextId = 1;

  constructor(private readonly vocations: Map<number, string> = new Map([[1, "Knight"]])) {}

  async listByAccount(accountId: number): Promise<Player[]> {
    return this.players.filter((p) => p.accountId === accountId);
  }

  async findById(id: number): Promise<Player | null> {
    return this.players.find((p) => p.id === id) ?? null;
  }

  async nameExists(name: string): Promise<boolean> {
    return this.players.some((p) => p.name.toLowerCase() === name.toLowerCase());
  }

  async vocationExists(vocationId: number): Promise<boolean> {
    return this.vocations.has(vocationId);
  }

  async create(input: NewPlayer): Promise<number> {
    const d = NEW_PLAYER_DEFAULTS;
    const id = this.nextId++;
    this.players.push({
      id,
      accountId: input.accountId,
      name: input.name,
      level: d.level,
      experience: d.experience,
      vocationId: input.vocationId,
      vocationName: this.vocations.get(input.vocationId) ?? null,
      health: d.health,
      healthMax: d.healthmax,
      mana: d.mana,
      manaMax: d.manamax,
      magicLevel: d.maglevel,
      skillAttack: d.skill_attack,
      skillDefense: d.skill_defense,
      balance: d.balance,
      sex: input.sex,
      townId: input.townId,
      serverId: input.serverId,
      currentLocationId: null,
      isOnline: false,
      outfitName: d.outfit_name,
    });
    return id;
  }

  /** Runs for each new character, as the starter gold does in the database (set by the e2e server). */
  onStarterRows: ((playerId: number) => Promise<unknown>) | null = null;

  async createStarterRows(playerId: number): Promise<void> {
    this.starterRowsFor.push(playerId);
    await this.onStarterRows?.(playerId);
  }

  async updateProgress(id: number, progress: PlayerProgress): Promise<void> {
    const player = this.players.find((p) => p.id === id);
    if (!player) return;
    for (const [key, value] of Object.entries(progress)) {
      if (value !== undefined) (player as unknown as Record<string, unknown>)[key] = value;
    }
  }
}
