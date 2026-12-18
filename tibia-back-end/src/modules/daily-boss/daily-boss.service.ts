import { createHash } from "node:crypto";
import type { PlayerService } from "../players/player.service.js";
import type { GemService } from "../gems/gem.service.js";
import type { StageRepository } from "../stages/stage.repository.js";
import { gameDay, nextGameDay } from "../../shared/game-day.js";

/** One stage boss a day for each character, among the stages its level opens. */
export const DAILY_BOSS_RULES = {
  bonusGems: 10,
} as const;

export class DailyBossService {
  constructor(
    private readonly stages: StageRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    private readonly now: () => number = Date.now,
  ) {}

  /** Today's boss for this character and whether its bonus was paid. */
  async today(accountId: number, playerId: number) {
    const player = await this.players.getOwned(accountId, playerId);
    const day = gameDay(this.now());
    const stage = await this.pick(playerId, player.level, day);
    return {
      day,
      resetsAt: nextGameDay(this.now()).toISOString(),
      bonusGems: DAILY_BOSS_RULES.bonusGems,
      stage: stage ? { id: stage.id, title: stage.title, levelRequired: stage.levelRequired } : null,
      claimed: stage ? await this.gems.dailyBossPaid(playerId, day) : false,
    };
  }

  /** Pays the bonus when a run clears today's boss stage; never throws. */
  async recordRun(playerId: number, level: number, stageId: string, cleared: boolean) {
    if (!cleared) return { gained: 0, balance: null as number | null };
    try {
      const day = gameDay(this.now());
      const stage = await this.pick(playerId, level, day);
      if (!stage || stage.id !== stageId) return { gained: 0, balance: null };
      return await this.gems.rewardDailyBoss(playerId, day, DAILY_BOSS_RULES.bonusGems);
    } catch {
      return { gained: 0, balance: null };
    }
  }

  private async pick(playerId: number, level: number, day: string) {
    const open = (await this.stages.list()).filter((s) => s.available && s.levelRequired <= level);
    if (open.length === 0) return null;
    const rank = (id: string) => createHash("sha256").update(`${day}:${playerId}:boss:${id}`).digest("hex");
    return open.reduce((best, s) => (rank(s.id) < rank(best.id) ? s : best));
  }
}
