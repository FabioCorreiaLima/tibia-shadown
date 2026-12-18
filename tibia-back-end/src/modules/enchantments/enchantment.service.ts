import { AppError } from "../../shared/errors.js";
import type { GemService } from "../gems/gem.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { EnchantmentRepository } from "./enchantment.repository.js";

/**
 * Enchantments from the mage: a bonus for some hours of real time. The game
 * reads the kinds and what each adds from here; the server keeps when each ends.
 */
export const ENCHANTMENT_RULES = {
  durationHours: 6,
  /** Renewing adds the hours to what is left, up to this many hours in total. */
  maxHours: 12,
  kinds: {
    lamina_ardente: { title: "Lâmina ardente", cost: 6, damagePercent: 10 },
    pele_de_pedra: { title: "Pele de pedra", cost: 6, defense: 3 },
    sangue_forte: { title: "Sangue forte", cost: 6, maxHealth: 40 },
  },
} as const;

export type EnchantmentKind = keyof typeof ENCHANTMENT_RULES.kinds;

const HOUR = 3_600_000;

export class EnchantmentService {
  constructor(
    private readonly enchantments: EnchantmentRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    private readonly now: () => number = Date.now,
  ) {}

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return { rules: ENCHANTMENT_RULES, active: await this.active(playerId) };
  }

  async apply(accountId: number, playerId: number, kind: string) {
    await this.players.getOwned(accountId, playerId);
    if (!(kind in ENCHANTMENT_RULES.kinds)) throw new AppError("Unknown enchantment", 404, "ENCHANTMENT_NOT_FOUND");
    const rule = ENCHANTMENT_RULES.kinds[kind as EnchantmentKind];
    const now = this.now();
    const current = (await this.enchantments.list(playerId)).find((e) => e.kind === kind);
    const left = current ? Math.max(0, current.expiresAt.getTime() - now) : 0;
    if (left + ENCHANTMENT_RULES.durationHours * HOUR > ENCHANTMENT_RULES.maxHours * HOUR) {
      throw new AppError("This enchantment already lasts as long as it can", 422, "ENCHANTMENT_FULL");
    }
    const paid = await this.gems.spendEnchantment(playerId, rule.cost, `${kind}:${now}`);
    const expiresAt = new Date(now + left + ENCHANTMENT_RULES.durationHours * HOUR);
    await this.enchantments.set(playerId, kind, expiresAt);
    return { kind, expiresAt: expiresAt.toISOString(), spent: rule.cost, gems: paid, active: await this.active(playerId) };
  }

  /** Only the ones still running, with the seconds they have left. */
  private async active(playerId: number) {
    const now = this.now();
    return (await this.enchantments.list(playerId))
      .filter((e) => e.expiresAt.getTime() > now)
      .map((e) => ({ kind: e.kind, expiresAt: e.expiresAt.toISOString(), secondsLeft: Math.floor((e.expiresAt.getTime() - now) / 1000) }));
  }
}
