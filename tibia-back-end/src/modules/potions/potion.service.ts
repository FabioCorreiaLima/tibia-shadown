import type { UnitOfWork } from "../../database/unit-of-work.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { STAMINA_RULES } from "../stamina/stamina-rules.js";
import type { StaminaService } from "../stamina/stamina.service.js";

/**
 * Drinking a potion from the bag. The stamina one works here, on the server; the
 * life ones only matter in the fight against the invasion's boss, whose blows run
 * in each player's game, so here they are only spent.
 */
export class PotionService {
  constructor(
    private readonly players: PlayerService,
    private readonly items: PlayerItemsService,
    private readonly stamina: StaminaService,
    /** Spending the potion and feeling it are one transaction: a refused potion stays in the bag. */
    private readonly uow: UnitOfWork,
  ) {}

  async drink(accountId: number, playerId: number, index: number) {
    return this.uow.run(async () => {
      await this.players.lockOwned(accountId, playerId);
      const drunk = await this.items.use(accountId, playerId, index);
      if (drunk.used !== STAMINA_RULES.potion.item) return drunk;
      return { ...drunk, stamina: await this.stamina.drinkPotion(accountId, playerId) };
    });
  }
}
