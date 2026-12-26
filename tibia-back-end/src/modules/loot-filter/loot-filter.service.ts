import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { LootPlan } from "../inventory/loot.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { LootFilterRepository } from "./loot-filter.repository.js";

/** What a hunt says it did; see PlayerItemsService.grantLoot. */
type HuntResult = Parameters<PlayerItemsService["grantLoot"]>[2];

/**
 * Items a character sells on the spot instead of carrying. They leave a hunt as
 * gold, at the price a merchant pays. A piece better than the ordinary one is
 * always kept, whatever the list says.
 */
export class LootFilterService {
  constructor(
    private readonly filter: LootFilterRepository,
    private readonly players: PlayerService,
    private readonly content: ContentService,
    private readonly items: PlayerItemsService,
    private readonly gold: GoldService,
    private readonly uow: UnitOfWork,
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number) {
    return { ignored: await this.filter.list(playerId) };
  }

  /** Puts an item in the list, or takes it out. */
  async set(accountId: number, playerId: number, itemKey: string, ignored: boolean) {
    const item = (await this.content.get()).items[itemKey];
    return this.uow.run(async () => {
      await this.players.lockOwned(accountId, playerId);
      if (!item || item.sell <= 0) throw new AppError("Merchants don't buy this", 404, "NOT_BOUGHT");
      await this.filter.set(playerId, itemKey, ignored);
      return this.statusOf(playerId);
    });
  }

  /**
   * Gives a hunt's items: what isn't in the list goes to the bag and the rest is
   * sold. `ref` names the hunt, so its sale is paid once. `balance` is null when
   * nothing was sold.
   */
  async deliver(playerId: number, plan: LootPlan, result: HuntResult, ref: string) {
    const ignored = new Set(await this.filter.list(playerId));
    const { items: catalog } = await this.content.get();
    const { refused, ...earned } = await this.items.grantLoot(playerId, plan, result,
      ({ id, quality }) => !quality && ignored.has(id) && (catalog[id]?.sell ?? 0) > 0);
    const gold = refused.reduce((sum, { id, qty }) => sum + catalog[id]!.sell * qty, 0);
    return {
      ...earned,
      sold: { items: refused.reduce((sum, { qty }) => sum + qty, 0), gold },
      balance: gold > 0 ? await this.gold.grant(playerId, gold, "loot_sale", ref) : null,
    };
  }
}
