import { randomInt } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { DustRepository } from "../forge/dust.repository.js";
import type { GoldService } from "../gold/gold.service.js";
import { qualityOf } from "../inventory/item-quality.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { CHEST_RULES, chestItems, type ChestRule } from "./chest-rules.js";

export class ChestService {
  constructor(
    private readonly players: PlayerService,
    private readonly content: ContentService,
    private readonly items: PlayerItemsService,
    private readonly gold: GoldService,
    private readonly dust: DustRepository,
    /** Taking the key and giving what was inside are one transaction: with a full bag the key stays. */
    private readonly uow: UnitOfWork,
    private readonly roll: (max: number) => number = (max) => randomInt(max),
  ) {}

  async open(accountId: number, playerId: number, chestKey: string) {
    const player = await this.players.getOwned(accountId, playerId);
    const chest = Object.hasOwn(CHEST_RULES.chests, chestKey) ? CHEST_RULES.chests[chestKey] : undefined;
    if (!chest) throw new AppError("Unknown chest", 404, "CHEST_NOT_FOUND");
    if (((await this.items.counts(playerId, [chest.key]))[chest.key] ?? 0) < 1) {
      throw new AppError("This chest needs its key", 422, "NO_KEY");
    }
    const found = {
      gold: this.between(chest.gold), dust: this.between(chest.dust),
      ...await this.pickPiece(chest, (player.vocationName ?? "").toLowerCase()),
    };
    return this.uow.run(async () => {
      await this.players.lock(playerId);
      await this.items.take(playerId, [{ id: chest.key, qty: 1 }]);
      const items = await this.items.give(playerId, [{ id: found.item, qty: 1, quality: found.quality }]);
      const gold = await this.gold.grant(playerId, found.gold, "chest", null);
      const dust = (await this.dust.grant(playerId, found.dust, "chest", null)).balance;
      return { chest: chestKey, found, gold, dust, items };
    });
  }

  private async pickPiece(chest: ChestRule, vocation: string) {
    const { items } = await this.content.get();
    const pool = chestItems(items, chest, vocation);
    if (pool.length === 0) throw new AppError("This chest is empty", 500, "CHEST_EMPTY");
    const item = pool[this.roll(pool.length)]!;
    return { item, quality: qualityOf(items[item]!, this.pickRarity(chest), this.roll) };
  }

  private pickRarity(chest: ChestRule): string {
    let left = this.roll(100);
    const odds = Object.entries(chest.rarities);
    for (const [rarity, chance] of odds) {
      left -= chance;
      if (left < 0) return rarity;
    }
    return odds.at(-1)![0];
  }

  private between([low, high]: readonly [number, number]) {
    return low + this.roll(high - low + 1);
  }
}
