import { dailyOrder } from "../../shared/daily-pick.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import type { GoldService } from "../gold/gold.service.js";
import { stageShare } from "../stages/run-experience.js";
import type { StageCatalog } from "../stages/stage-catalog.js";
import { gameDay, nextGameDay } from "../../shared/game-day.js";

/** One stage boss a day for each character, among the stages its level opens. */
export const DAILY_BOSS_RULES = {
  /** In the first stages; the later ones pay more, as they do for experience. */
  bonusGold: 100,
} as const;

export class DailyBossService {
  constructor(
    private readonly stages: Pick<StageCatalog, "list">,
    private readonly players: PlayerService,
    private readonly gold: GoldService,
    private readonly now: () => number = Date.now,
  ) {}

  /** Today's boss for this character and whether its bonus was paid. */
  async today(accountId: number, playerId: number) {
    return this.todayOf(await this.players.getOwned(accountId, playerId));
  }

  /** The same for other services (ownership already checked). */
  async todayOf({ id: playerId, level }: Player) {
    const day = gameDay(this.now());
    const stage = await this.pick(playerId, level, day);
    return {
      day,
      resetsAt: nextGameDay(this.now()).toISOString(),
      bonusGold: stage ? bonusOf(stage.levelRequired) : 0,
      stage: stage ? { id: stage.id, title: stage.title, levelRequired: stage.levelRequired } : null,
      claimed: stage ? await this.gold.wasPaid(playerId, "daily_boss", day) : false,
    };
  }

  /** Pays the bonus when a run clears today's boss stage. */
  async recordRun(player: Player, stageId: string, cleared: boolean): Promise<{ gained: number; balance: number | null }> {
    const nothing = { gained: 0, balance: null };
    if (!cleared) return nothing;
    const day = gameDay(this.now());
    const stage = await this.pick(player.id, player.level, day);
    if (stage?.id !== stageId) return nothing;
    if (await this.gold.wasPaid(player.id, "daily_boss", day)) return nothing;
    const gained = bonusOf(stage.levelRequired);
    return { gained, balance: await this.gold.grant(player.id, gained, "daily_boss", day) };
  }

  private async pick(playerId: number, level: number, day: string) {
    const open = (await this.stages.list()).filter((s) => s.available && s.levelRequired <= level);
    return dailyOrder(open, `${day}:${playerId}:boss`, (s) => s.id)[0] ?? null;
  }
}

function bonusOf(stageLevel: number): number {
  return Math.round(DAILY_BOSS_RULES.bonusGold * stageShare(stageLevel));
}
