import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, NotFoundError } from "../../shared/errors.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import type { GemService } from "../gems/gem.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { LootTableRepository } from "../inventory/loot-table.repository.js";
import type { PlayerService } from "../players/player.service.js";
import { BESTIARY_RULES, believedKills, stepGold, stepsReached } from "./bestiary-rules.js";
import type { BestiaryMonster, BestiaryRepository, MonsterKills } from "./bestiary.repository.js";

/** The monsters only change by hand, on the site or in a migration. */
const MONSTERS_TTL_MS = 60_000;

/** A step of the bestiary reached in a hunt. */
interface StepReached { key: string; name: string; kills: number }

/** The monsters each character beat, by kind: what it earns for them and how much harder it hits them. */
export class BestiaryService {
  private readonly monsters: TtlCache<BestiaryMonster[]>;

  constructor(
    private readonly bestiary: BestiaryRepository,
    private readonly residents: LootTableRepository,
    private readonly players: PlayerService,
    private readonly gold: GoldService,
    private readonly gems: GemService,
    /** Marking a prize as taken and paying it are one transaction. */
    private readonly uow: UnitOfWork,
    now: () => number = Date.now,
  ) {
    this.monsters = new TtlCache(MONSTERS_TTL_MS, now);
  }

  async status(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** The same for other services (ownership already checked). */
  async statusOf(playerId: number) {
    const kills = new Map((await this.bestiary.kills(playerId)).map((k) => [k.key, k]));
    return {
      steps: BESTIARY_RULES.steps.map(({ kills: needed, damagePercent, gems }) => ({ kills: needed, damagePercent, gems })),
      monsters: (await this.list()).map((m) => viewOf(m, kills.get(m.key))),
    };
  }

  /**
   * Counts a finished hunt. The game says how many of each kind fell; `accepted`
   * is what the server allowed for the whole hunt. Returns the steps it reached.
   */
  async recordRun(playerId: number, stageId: string, claimed: Record<string, number>, accepted: number): Promise<StepReached[]> {
    const residents = (await this.residents.forStage(stageId)).filter((m) => !m.boss && m.quantity > 0);
    const kills = believedKills(claimed, new Set(residents.map((m) => m.key)), accepted);
    if (kills.size === 0) return [];
    return (await this.bestiary.add(playerId, kills)).flatMap(({ key, kills: now }) => {
      const step = stepsReached(now);
      if (step === stepsReached(now - kills.get(key)!)) return [];
      return [{ key, name: residents.find((m) => m.key === key)!.name, kills: BESTIARY_RULES.steps[step - 1]!.kills }];
    });
  }

  /** Pays every prize of a monster that is waiting. */
  async claim(accountId: number, playerId: number, key: string) {
    const monster = (await this.list()).find((m) => m.key === key);
    return this.uow.run(async () => {
      await this.players.lockOwned(accountId, playerId);
      if (!monster) throw new NotFoundError("Monster");
      const row = (await this.bestiary.kills(playerId)).find((k) => k.key === key);
      const reached = stepsReached(row?.kills ?? 0);
      if (!row || row.claimed >= reached || !(await this.bestiary.claim(playerId, key, reached))) {
        throw new AppError("There is no prize for this monster now", 409, "BESTIARY_NOTHING");
      }
      const paid = { gold: 0, gems: 0 };
      const balance = { gold: 0, gems: 0 };
      for (let step = row.claimed; step < reached; step++) {
        const rule = BESTIARY_RULES.steps[step]!;
        const ref = `${key}:${rule.kills}`;
        const gold = stepGold(rule, monster.level);
        balance.gold = await this.gold.grant(playerId, gold, "bestiary", ref);
        balance.gems = (await this.gems.reward(playerId, rule.gems, "bestiary", ref)).balance;
        paid.gold += gold;
        paid.gems += rule.gems;
      }
      return { monster: viewOf(monster, { ...row, claimed: reached }), gained: paid, ...balance };
    });
  }

  private list() {
    return this.monsters.get("all", () => this.bestiary.monsters());
  }
}

function viewOf({ key, name, level }: BestiaryMonster, row?: MonsterKills) {
  return {
    key, name, level, kills: row?.kills ?? 0, claimed: row?.claimed ?? 0,
    /** Gold of each step, in the order of `steps`. */
    gold: BESTIARY_RULES.steps.map((s) => stepGold(s, level)),
  };
}
