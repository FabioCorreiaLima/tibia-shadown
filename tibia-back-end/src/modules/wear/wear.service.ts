import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { EnchantmentService } from "../enchantments/enchantment.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { WearRepository } from "./wear.repository.js";

/**
 * Worn weapons and armor lose one use in each finished hunt and each invasion
 * the character fought in. How many uses an item has comes from
 * home_item.max_durability; items without it never wear. At zero the item
 * gives nothing and can't be put on until the smith repairs it. Like the
 * forge, the wear goes by the kind of item, not by each copy.
 */
export const WEAR_RULES = {
  /** Gold for each lost use, by rarity. */
  repairPerUse: { common: 1, uncommon: 2, rare: 4, epic: 7, legendary: 12 } as Record<string, number>,
} as const;

export class WearService {
  constructor(
    private readonly wear: WearRepository,
    private readonly players: PlayerService,
    private readonly content: ContentService,
    private readonly items: PlayerItemsService,
    private readonly gold: GoldService,
    private readonly enchantments: EnchantmentService,
    /** Paying and repairing are one transaction. */
    private readonly uow: UnitOfWork,
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number) {
    return { rules: WEAR_RULES, wear: await this.wear.list(playerId) };
  }

  /**
   * Spends one use of everything worn, and one of each enchantment on it. The
   * two counts are apart: what is already broken gives nothing, so it spends
   * none, and its enchantment waits for the repair. Called inside the transaction that records the
   * hunt or pays the invasion; `equipment` is what is worn, when that change already read it.
   */
  async spendUse(playerId: number, equipment?: Record<string, string>) {
    await this.players.lock(playerId);
    const catalog = (await this.content.get()).items;
    const left = new Map((await this.wear.list(playerId)).map((w) => [w.itemKey, w.usesLeft]));
    const worn = new Set(Object.values(equipment ?? (await this.items.load(playerId)).equipment));
    const used = new Set<string>();
    const spent: { itemKey: string; usesLeft: number }[] = [];
    for (const itemKey of worn) {
      const max = catalog[itemKey]?.durability ?? 0;
      if (max <= 0) {
        used.add(itemKey);
        continue;
      }
      const before = Math.min(left.get(itemKey) ?? max, max);
      if (before <= 0) continue;
      used.add(itemKey);
      spent.push({ itemKey, usesLeft: before - 1 });
      left.set(itemKey, before - 1);
    }
    await this.wear.save(playerId, spent);
    const { ended, active } = await this.enchantments.spendUse(playerId, used);
    return {
      wear: [...left].map(([itemKey, usesLeft]) => ({ itemKey, usesLeft })),
      broken: spent.filter((s) => s.usesLeft === 0).map((s) => s.itemKey),
      endedEnchantments: ended, enchantments: active,
    };
  }

  /** Repairs one item, or everything the character has when none is named. */
  async repair(accountId: number, playerId: number, itemKey?: string) {
    await this.players.getOwned(accountId, playerId);
    const catalog = (await this.content.get()).items;
    return this.uow.run(async () => {
      // Two repairs at once wait here, so the same wear is never paid twice.
      await this.players.lock(playerId);
      const { bag, equipment } = await this.items.load(playerId);
      const owned = new Set([...bag.map((s) => s.id), ...Object.values(equipment)]);
      const jobs = (await this.wear.list(playerId))
        .filter((w) => owned.has(w.itemKey) && (itemKey === undefined || w.itemKey === itemKey))
        .map((w) => ({ itemKey: w.itemKey, cost: repairCost(catalog[w.itemKey], w.usesLeft) }))
        .filter((job) => job.cost > 0);
      if (jobs.length === 0) throw new AppError("Nothing to repair", 422, "NOTHING_TO_REPAIR");
      const spent = jobs.reduce((sum, job) => sum + job.cost, 0);
      const gold = await this.gold.spend(playerId, spent, "repair", null, "This repair");
      await this.wear.clear(playerId, jobs.map((job) => job.itemKey));
      return { repaired: jobs.map((job) => job.itemKey), spent, gold, rules: WEAR_RULES, wear: await this.wear.list(playerId) };
    });
  }
}

export function repairCost(item: { durability?: number; rarity: string } | undefined, usesLeft: number) {
  const lost = Math.max(0, (item?.durability ?? 0) - usesLeft);
  return lost * (WEAR_RULES.repairPerUse[item?.rarity ?? "common"] ?? 1);
}
