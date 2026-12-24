import { dailyOrder } from "../../shared/daily-pick.js";
import { gameDay, nextGameDay } from "../../shared/game-day.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import type { LootTableRepository } from "../inventory/loot-table.repository.js";
import type { DailyCreature, DailyCreatureRepository } from "./daily-creature.repository.js";

/** The list is part of the game's content and every hunt asks for it. */
const LIST_TTL_MS = 60_000;

/** One kind of monster a day, the same for every player, that leaves more experience. */
export class DailyCreatureService {
  private readonly list: TtlCache<DailyCreature[]>;

  constructor(
    private readonly creatures: DailyCreatureRepository,
    private readonly monsters: LootTableRepository,
    private readonly now: () => number = Date.now,
  ) {
    this.list = new TtlCache(LIST_TTL_MS, now);
  }

  async today() {
    const day = gameDay(this.now());
    const creature = dailyOrder(await this.list.get("all", () => this.creatures.list()), day, (c) => c.family)[0] ?? null;
    return { day, resetsAt: nextGameDay(this.now()).toISOString(), creature };
  }

  /**
   * How much more experience a hunt in this stage pays today. The server only
   * knows how many monsters fell, not which, so the creature of the day counts
   * by how common its family is in the stage.
   */
  async experienceMultiplier(stageId: string) {
    const { creature } = await this.today();
    if (!creature) return 1;
    const common = (await this.monsters.forStage(stageId)).filter((m) => !m.boss);
    const total = common.reduce((sum, m) => sum + m.quantity, 0);
    if (total <= 0) return 1;
    const share = common.filter((m) => m.family === creature.family).reduce((sum, m) => sum + m.quantity, 0) / total;
    return 1 + (creature.experienceMultiplier - 1) * share;
  }
}
