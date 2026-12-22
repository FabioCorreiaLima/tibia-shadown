import { randomInt } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import { gameDay, nextGameDay } from "../../shared/game-day.js";
import type { DustRepository } from "../forge/dust.repository.js";
import type { GemService } from "../gems/gem.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { experienceForLevel } from "../stages/run-experience.js";
import { ROULETTE_RULES, sliceAt, type RoulettePrize, type RouletteWheel } from "./roulette-rules.js";

/** What a slice is worth to one character. */
export interface PrizeView {
  kind: RoulettePrize["kind"];
  amount: number;
  chance: number;
  item?: string;
}

export class RouletteService {
  constructor(
    private readonly players: PlayerService,
    private readonly items: PlayerItemsService,
    private readonly gold: GoldService,
    private readonly gems: GemService,
    private readonly dust: DustRepository,
    /** Paying and receiving the prize are one transaction. */
    private readonly uow: UnitOfWork,
    private readonly clock: () => number = Date.now,
    private readonly roll: (max: number) => number = (max) => randomInt(max),
  ) {}

  /** The wheels, with each prize as this character would get it, and the spins left today. */
  async view(accountId: number, playerId: number) {
    const player = await this.players.getOwned(accountId, playerId);
    const now = this.clock();
    const used = await this.usedSpins(playerId, gameDay(now));
    return {
      wheels: Object.fromEntries(Object.entries(ROULETTE_RULES.wheels).map(([key, wheel]) => [key, {
        title: wheel.title, cost: wheel.cost, prizes: wheel.prizes.map((p) => prizeFor(p, player.level)),
      }])),
      spinsPerDay: ROULETTE_RULES.spinsPerDay,
      spinsLeft: Math.max(0, ROULETTE_RULES.spinsPerDay - used),
      nextAt: nextGameDay(now).toISOString(),
    };
  }

  async spin(accountId: number, playerId: number, wheelKey: string) {
    await this.players.getOwned(accountId, playerId);
    const wheel = Object.hasOwn(ROULETTE_RULES.wheels, wheelKey) ? ROULETTE_RULES.wheels[wheelKey] : undefined;
    if (!wheel) throw new AppError("Unknown wheel", 404, "WHEEL_NOT_FOUND");
    const day = gameDay(this.clock());
    return this.uow.run(async () => {
      // Locked, so two spins at once are counted one after the other.
      await this.players.lock(playerId);
      const used = await this.usedSpins(playerId, day);
      if (used >= ROULETTE_RULES.spinsPerDay) throw new AppError("No spins left today", 422, "NO_SPINS_LEFT");
      await this.assertPrizesFit(playerId, wheel);
      const ref = `${day}#${used + 1}`;
      await this.gold.spend(playerId, wheel.cost, "roulette", ref, "A spin");
      const slice = sliceAt(wheel.prizes, this.roll(100));
      const { level } = await this.players.load(playerId);
      const prize = prizeFor(wheel.prizes[slice]!, level);
      const given = await this.give(playerId, prize, ref);
      return { wheel: wheelKey, slice, prize, spinsLeft: ROULETTE_RULES.spinsPerDay - used - 1, gold: await this.gold.balance(playerId), ...given };
    });
  }

  /** Hands over the prize; returns only what changed besides the gold. */
  private async give(playerId: number, prize: PrizeView, ref: string) {
    switch (prize.kind) {
      case "gold":
        await this.gold.grant(playerId, prize.amount, "roulette_prize", ref);
        return {};
      case "gems":
        return { gems: (await this.gems.reward(playerId, prize.amount, "roulette", ref)).balance };
      case "dust":
        return { dust: (await this.dust.grant(playerId, prize.amount, "roulette", ref)).balance };
      case "experience":
        return { experience: await this.players.grantExperience(playerId, prize.amount) };
      case "item":
        return { items: await this.items.give(playerId, [{ id: prize.item!, qty: prize.amount }]) };
    }
  }

  /** Before the roll: refusing only after it would let a full bag dodge the items for free. */
  private async assertPrizesFit(playerId: number, wheel: RouletteWheel) {
    for (const prize of wheel.prizes) {
      if (prize.kind === "item") await this.items.assertFits(playerId, [{ id: prize.item, qty: prize.amount }]);
    }
  }

  /** Every spin is paid once, with the day in its ref. */
  private usedSpins(playerId: number, day: string) {
    return this.gold.timesPaid(playerId, "roulette", `${day}#`);
  }
}

function prizeFor(prize: RoulettePrize, level: number): PrizeView {
  if (prize.kind !== "experience") return { ...prize };
  const amount = Math.max(ROULETTE_RULES.minExperience, Math.round(experienceForLevel(level) * prize.levelShare));
  return { kind: prize.kind, chance: prize.chance, amount };
}
