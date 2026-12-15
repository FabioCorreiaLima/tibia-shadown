import type { PlayerService } from "../players/player.service.js";
import type { SpellRepository } from "../spells/spell.repository.js";
import type { InventoryRepository } from "./inventory.repository.js";

/** What a character carries and knows. Every read checks ownership first. */
export class InventoryService {
  constructor(
    private readonly inventory: InventoryRepository,
    private readonly spells: SpellRepository,
    private readonly players: PlayerService,
  ) {}

  async bag(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.inventory.findBag(playerId);
  }

  async equipment(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return { items: await this.inventory.findEquipment(playerId) };
  }

  async spellbook(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return { items: await this.spells.listForPlayer(playerId) };
  }
}
