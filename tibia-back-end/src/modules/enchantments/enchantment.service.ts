import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { ENCHANTMENT_RULES, type EnchantmentKind } from "./enchantment-rules.js";
import type { EnchantmentRepository } from "./enchantment.repository.js";

export class EnchantmentService {
  constructor(
    private readonly enchantments: EnchantmentRepository,
    private readonly players: PlayerService,
    private readonly gold: GoldService,
    private readonly items: PlayerItemsService,
    /** Paying, taking the materials and setting the enchantment are one transaction. */
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number) {
    return { rules: ENCHANTMENT_RULES, active: await this.active(playerId) };
  }

  /**
   * Puts the enchantment on the item worn in its slot. The worn item and the
   * materials are read from the bag and gear kept on the server; the gold and
   * the materials are taken here.
   */
  async apply(accountId: number, playerId: number, kind: string) {
    await this.players.getOwned(accountId, playerId);
    if (!Object.hasOwn(ENCHANTMENT_RULES.kinds, kind)) throw new AppError("Unknown enchantment", 404, "ENCHANTMENT_NOT_FOUND");
    const rule = ENCHANTMENT_RULES.kinds[kind as EnchantmentKind];

    const carried = await this.items.load(playerId);
    const itemKey = carried.equipment[rule.slot] ?? "";
    if (!itemKey) {
      throw new AppError(rule.slot === "weapon" ? "Wear a weapon first" : "Wear a body armor first", 422, "NO_ITEM_IN_SLOT");
    }
    // Looked at once without locking so the player gets the clearest error; it is
    // checked again below, after the gold is taken (which locks the wallet).
    await this.assertNotFull(playerId, kind, itemKey);
    const counts = await this.items.counts(playerId, Object.keys(rule.materials));
    const missing = Object.entries(rule.materials).filter(([key, qty]) => (counts[key] ?? 0) < qty);
    if (missing.length > 0) {
      throw new AppError(`Missing materials: ${missing.map(([key]) => key).join(", ")}`, 422, "MISSING_MATERIALS");
    }

    const ref = `${kind}:${itemKey}:${this.now()}`;
    return this.uow.run(async () => {
      const paid = await this.gold.spend(playerId, rule.cost, "enchantment", ref, "This enchantment");
      // Two applies at once for one character wait here for each other, so the
      // second sees what the first did.
      const all = await this.assertNotFull(playerId, kind, itemKey);
      const items = await this.items.take(playerId, Object.entries(rule.materials).map(([id, qty]) => ({ id, qty })));
      // One enchantment per item: another kind on the same item comes off.
      for (const other of all) {
        if (other.kind !== kind && other.itemKey === itemKey) await this.enchantments.remove(playerId, other.kind);
      }
      await this.enchantments.set(playerId, kind, ENCHANTMENT_RULES.uses, itemKey);
      return {
        kind, itemKey, usesLeft: ENCHANTMENT_RULES.uses, spent: rule.cost, gold: paid,
        materials: rule.materials, active: await this.active(playerId), items,
      };
    });
  }

  /** Throws when this kind is already on the same item with every use left. */
  private async assertNotFull(playerId: number, kind: string, itemKey: string) {
    const all = await this.enchantments.list(playerId);
    if (all.some((e) => e.kind === kind && e.itemKey === itemKey && e.usesLeft >= ENCHANTMENT_RULES.uses)) {
      throw new AppError("This enchantment still has every use", 422, "ENCHANTMENT_FULL");
    }
    return all;
  }

  /**
   * Spends one use of each enchantment on these items and takes off the ones
   * that ran out. Returns the kinds that ended and what is still active.
   */
  async spendUse(playerId: number, items: Set<string>) {
    const ended: string[] = [];
    const active: { kind: string; itemKey: string; usesLeft: number }[] = [];
    for (const e of await this.active(playerId)) {
      if (!items.has(e.itemKey)) {
        active.push(e);
        continue;
      }
      if (e.usesLeft > 1) {
        await this.enchantments.set(playerId, e.kind, e.usesLeft - 1, e.itemKey);
        active.push({ ...e, usesLeft: e.usesLeft - 1 });
        continue;
      }
      await this.enchantments.remove(playerId, e.kind);
      ended.push(e.kind);
    }
    return { ended, active };
  }

  /** The ones with uses left and the item they are on (ownership already checked). */
  async active(playerId: number) {
    return (await this.enchantments.list(playerId))
      .flatMap((e) => (e.usesLeft > 0 && e.itemKey ? [{ kind: e.kind, itemKey: e.itemKey, usesLeft: e.usesLeft }] : []));
  }
}
