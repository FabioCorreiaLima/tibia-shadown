import { NoopUnitOfWork, type Transaction, type UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { EnchantmentRepository } from "./enchantment.repository.js";

/**
 * Enchantments from the mage Selene. Each one goes on the item the character
 * wears in one slot (the weapon, or the body armor), costs gold and materials,
 * and lasts some hours of real time. Its bonus only counts while that item is
 * worn. An item holds one enchantment.
 */
export const ENCHANTMENT_RULES = {
  durationHours: 6,
  /** Renewing adds the hours to what is left, up to this many hours in total. */
  maxHours: 12,
  /** Slots that can hold an enchantment: only weapons and body armor, for now. */
  slots: ["weapon", "body"],
  kinds: {
    lamina_ardente: {
      title: "Lâmina ardente", slot: "weapon", cost: 400, damagePercent: 10,
      materials: { cristal_flamejante: 5, marfim_afiado: 3 },
    },
    pele_de_pedra: {
      title: "Pele de pedra", slot: "body", cost: 400, defense: 3,
      materials: { cerne_petreo: 5, quitina_refrataria: 3 },
    },
    sangue_forte: {
      title: "Sangue forte", slot: "body", cost: 400, maxHealth: 40,
      materials: { seiva_apodrecida: 5, calice_abencoado: 3 },
    },
  },
} as const;

export type EnchantmentKind = keyof typeof ENCHANTMENT_RULES.kinds;

const HOUR = 3_600_000;

export class EnchantmentService {
  constructor(
    private readonly enchantments: EnchantmentRepository,
    private readonly players: PlayerService,
    private readonly gold: GoldService,
    private readonly items: PlayerItemsService,
    private readonly now: () => number = Date.now,
    /** Paying, taking the materials and setting the enchantment are one transaction. */
    private readonly uow: UnitOfWork = new NoopUnitOfWork(),
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return { rules: ENCHANTMENT_RULES, active: await this.active(playerId) };
  }

  /**
   * Puts the enchantment on the item worn in its slot. The worn item and the
   * materials are read from the bag and gear kept on the server; the gold and
   * the materials are taken here.
   */
  async apply(accountId: number, playerId: number, kind: string) {
    await this.players.getOwned(accountId, playerId);
    if (!(kind in ENCHANTMENT_RULES.kinds)) throw new AppError("Unknown enchantment", 404, "ENCHANTMENT_NOT_FOUND");
    const rule = ENCHANTMENT_RULES.kinds[kind as EnchantmentKind];

    const carried = await this.items.load(playerId);
    const itemKey = carried.equipment[rule.slot] ?? "";
    if (!itemKey) {
      throw new AppError(rule.slot === "weapon" ? "Wear a weapon first" : "Wear a body armor first", 422, "NO_ITEM_IN_SLOT");
    }
    // Looked at once without locking so the player gets the clearest error; the
    // time left is read again below, after the gold is taken (which locks the wallet).
    await this.timeLeft(playerId, kind, itemKey, null);
    const counts = await this.items.counts(playerId, Object.keys(rule.materials));
    const missing = Object.entries(rule.materials).filter(([key, qty]) => (counts[key] ?? 0) < qty);
    if (missing.length > 0) {
      throw new AppError(`Missing materials: ${missing.map(([key]) => key).join(", ")}`, 422, "MISSING_MATERIALS");
    }

    const now = this.now();
    const ref = `${kind}:${itemKey}:${now}`;
    return this.uow.run(async (tx) => {
      const paid = await this.gold.spend(playerId, rule.cost, "enchantment", ref, "This enchantment", tx);
      // Two applies at once for one character wait here for each other, so the
      // second sees the time the first added.
      const { left, all } = await this.timeLeft(playerId, kind, itemKey, tx);
      const items = await this.items.take(playerId, Object.entries(rule.materials).map(([id, qty]) => ({ id, qty })), tx);
      // One enchantment per item: another kind on the same item comes off.
      for (const other of all) {
        if (other.kind !== kind && other.itemKey === itemKey) await this.enchantments.remove(playerId, other.kind, tx);
      }
      const expiresAt = new Date(now + left + ENCHANTMENT_RULES.durationHours * HOUR);
      await this.enchantments.set(playerId, kind, expiresAt, itemKey, tx);
      return {
        kind, itemKey, expiresAt: expiresAt.toISOString(), spent: rule.cost, gold: paid,
        materials: rule.materials, active: await this.active(playerId, tx), items,
      };
    });
  }

  /** Milliseconds left on this kind when it is on the same item (renewing only adds time then); throws when full. */
  private async timeLeft(playerId: number, kind: string, itemKey: string, tx: Transaction | null) {
    const all = await this.enchantments.list(playerId, tx ?? undefined);
    const current = all.find((e) => e.kind === kind);
    const left = current && current.itemKey === itemKey ? Math.max(0, current.expiresAt.getTime() - this.now()) : 0;
    if (left + ENCHANTMENT_RULES.durationHours * HOUR > ENCHANTMENT_RULES.maxHours * HOUR) {
      throw new AppError("This enchantment already lasts as long as it can", 422, "ENCHANTMENT_FULL");
    }
    return { left, all };
  }

  /** Only the ones still running, with the item they are on and the seconds left. */
  /** Enchantments still running, for other services (ownership already checked). */
  activeFor(playerId: number) {
    return this.active(playerId);
  }

  private async active(playerId: number, tx?: Transaction) {
    const now = this.now();
    return (await this.enchantments.list(playerId, tx))
      .filter((e) => e.expiresAt.getTime() > now && e.itemKey)
      .map((e) => ({
        kind: e.kind, itemKey: e.itemKey, expiresAt: e.expiresAt.toISOString(),
        secondsLeft: Math.floor((e.expiresAt.getTime() - now) / 1000),
      }));
  }
}
