import type { UnitOfWork } from "../../database/unit-of-work.js";
import type { GemService } from "../gems/gem.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { WearService } from "../wear/wear.service.js";

/** Pays who fought a world invasion: gold, gems on a win, and one use of the gear. */
export class RaidRewardService {
  constructor(
    private readonly players: PlayerService,
    private readonly gold: GoldService,
    private readonly gems: GemService,
    private readonly wear: WearService,
    /** The two currencies and the wear are one transaction. */
    private readonly uow: UnitOfWork,
  ) {}

  /**
   * `ref` names the invasion, which pays each character once: a server that
   * restarts in the middle runs it again, and that one answers null.
   */
  pay(playerId: number, gold: number, gems: number, ref: string) {
    return this.uow.run(async () => {
      await this.players.lock(playerId);
      if (await this.gold.wasPaid(playerId, "raid", ref) || await this.gems.wasPaid(playerId, "raid", ref)) return null;
      return {
        goldBalance: gold > 0 ? await this.gold.grant(playerId, gold, "raid", ref) : null,
        gemsBalance: gems > 0 ? (await this.gems.reward(playerId, gems, "raid", ref)).balance : null,
        gear: await this.wear.spendUse(playerId),
      };
    });
  }
}
