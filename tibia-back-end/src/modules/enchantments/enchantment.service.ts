import { AppError } from "../../shared/errors.js";
import type { GameStateRepository } from "../game-state/game-state.repository.js";
import type { GoldService } from "../gold/gold.service.js";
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
      materials: { brasa_eterna: 5, presa_afiada: 3 },
    },
    pele_de_pedra: {
      title: "Pele de pedra", slot: "body", cost: 400, defense: 3,
      materials: { fragmento_de_granito: 5, cristal_do_eco: 3 },
    },
    sangue_forte: {
      title: "Sangue forte", slot: "body", cost: 400, maxHealth: 40,
      materials: { seiva_rubra: 5, po_de_osso_bento: 3 },
    },
  },
} as const;

export type EnchantmentKind = keyof typeof ENCHANTMENT_RULES.kinds;

const HOUR = 3_600_000;

type Bag = Array<{ id: string; qty: number }>;

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/** The bag and the worn items in the game's save (state.player.inventory). */
export function readInventory(state: Record<string, unknown> | null | undefined) {
  const player = state && isObject(state.player) ? state.player : null;
  const inventory = player && isObject(player.inventory) ? player.inventory : null;
  const equipment = inventory && isObject(inventory.equipment) ? inventory.equipment : {};
  const rawBag: unknown[] = inventory && Array.isArray(inventory.bag) ? inventory.bag : [];
  const bag: Bag = rawBag
    .filter(isObject)
    .map((e) => ({ ...e, id: String(e.id ?? ""), qty: Math.max(0, Math.floor(Number(e.qty ?? 0))) }));
  return { player, inventory, equipment: equipment as Record<string, unknown>, bag };
}

export function countIn(bag: Bag, itemKey: string): number {
  return bag.filter((e) => e.id === itemKey).reduce((sum, e) => sum + e.qty, 0);
}

/** Takes `qty` copies of the item out of the bag, from the first stacks on. */
export function takeFrom(bag: Bag, itemKey: string, qty: number): Bag {
  let left = qty;
  const out: Bag = [];
  for (const entry of bag) {
    if (entry.id === itemKey && left > 0) {
      const used = Math.min(left, entry.qty);
      left -= used;
      if (entry.qty - used > 0) out.push({ ...entry, qty: entry.qty - used });
    } else {
      out.push(entry);
    }
  }
  return out;
}

export class EnchantmentService {
  constructor(
    private readonly enchantments: EnchantmentRepository,
    private readonly players: PlayerService,
    private readonly gold: GoldService,
    private readonly states: GameStateRepository,
    private readonly now: () => number = Date.now,
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return { rules: ENCHANTMENT_RULES, active: await this.active(playerId) };
  }

  /**
   * Puts the enchantment on the item worn in its slot. The game saves first, so
   * the server reads the worn item and the materials from the save, takes the
   * materials out of it and charges the gold.
   */
  async apply(accountId: number, playerId: number, kind: string) {
    await this.players.getOwned(accountId, playerId);
    if (!(kind in ENCHANTMENT_RULES.kinds)) throw new AppError("Unknown enchantment", 404, "ENCHANTMENT_NOT_FOUND");
    const rule = ENCHANTMENT_RULES.kinds[kind as EnchantmentKind];

    const saved = await this.states.find(playerId);
    const { player, inventory, equipment, bag } = readInventory(saved?.state);
    const worn = equipment[rule.slot];
    const itemKey = typeof worn === "string" ? worn : "";
    if (!itemKey) {
      throw new AppError(rule.slot === "weapon" ? "Wear a weapon first" : "Wear a body armor first", 422, "NO_ITEM_IN_SLOT");
    }
    const now = this.now();
    const all = await this.enchantments.list(playerId);
    const current = all.find((e) => e.kind === kind);
    // Renewing only adds time when it stays on the same item.
    const left = current && current.itemKey === itemKey ? Math.max(0, current.expiresAt.getTime() - now) : 0;
    if (left + ENCHANTMENT_RULES.durationHours * HOUR > ENCHANTMENT_RULES.maxHours * HOUR) {
      throw new AppError("This enchantment already lasts as long as it can", 422, "ENCHANTMENT_FULL");
    }
    const missing = Object.entries(rule.materials).filter(([key, qty]) => countIn(bag, key) < qty);
    if (missing.length > 0) {
      throw new AppError(`Missing materials: ${missing.map(([key]) => key).join(", ")}`, 422, "MISSING_MATERIALS");
    }

    const paid = await this.gold.spend(playerId, rule.cost, "enchantment", `${kind}:${itemKey}:${now}`, "This enchantment");

    // The materials leave the save on the server too, so they can't be used twice.
    let newBag = bag;
    for (const [key, qty] of Object.entries(rule.materials)) newBag = takeFrom(newBag, key, qty);
    if (saved && player && inventory) {
      const state = { ...saved.state, player: { ...player, inventory: { ...inventory, bag: newBag } } };
      await this.states.save(playerId, state);
    }

    // One enchantment per item: another kind on the same item comes off.
    for (const other of all) {
      if (other.kind !== kind && other.itemKey === itemKey) await this.enchantments.remove(playerId, other.kind);
    }
    const expiresAt = new Date(now + left + ENCHANTMENT_RULES.durationHours * HOUR);
    await this.enchantments.set(playerId, kind, expiresAt, itemKey);
    return {
      kind, itemKey, expiresAt: expiresAt.toISOString(), spent: rule.cost, gold: paid,
      materials: rule.materials, active: await this.active(playerId),
    };
  }

  /** Only the ones still running, with the item they are on and the seconds left. */
  private async active(playerId: number) {
    const now = this.now();
    return (await this.enchantments.list(playerId))
      .filter((e) => e.expiresAt.getTime() > now && e.itemKey)
      .map((e) => ({
        kind: e.kind, itemKey: e.itemKey, expiresAt: e.expiresAt.toISOString(),
        secondsLeft: Math.floor((e.expiresAt.getTime() - now) / 1000),
      }));
  }
}
