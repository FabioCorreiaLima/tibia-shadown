import type { UnitOfWork } from "../../database/unit-of-work.js";
import { randomRoll, type Roll } from "../../shared/chance.js";
import { AppError } from "../../shared/errors.js";
import { gameDayStart } from "../../shared/game-day.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import type { ContentService } from "../content/content.service.js";
import type { EnchantmentService } from "../enchantments/enchantment.service.js";
import type { ForgeService } from "../forge/forge.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { assertUnlocked } from "../players/unlock-rules.js";
import { bracketOfLevel } from "../ranking/ranking.service.js";
import { DUEL_RULES, seasonOf, simulateDuel, type DuelOutcome, type DuelStats } from "./duel-rules.js";
import type { DuelRecord, DuelRepository, DuelStanding } from "./duel.repository.js";
import { DUEL_POINTS } from "./duel.repository.js";
import { fighterStats } from "./fighter-stats.js";

/** The season table is read by everyone who opens the arena; a duel fought here renews it at once. */
const TABLE_TTL_MS = 30_000;

export class DuelService {
  private readonly tables: TtlCache<DuelStanding[]>;

  constructor(
    private readonly duels: DuelRepository,
    private readonly players: PlayerService,
    private readonly items: PlayerItemsService,
    private readonly content: ContentService,
    private readonly gold: GoldService,
    private readonly forge: ForgeService,
    private readonly enchantments: EnchantmentService,
    /** Saving a duel and paying its winner are one transaction. */
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
    readonly roll: Roll = randomRoll,
  ) {
    this.tables = new TtlCache(TABLE_TTL_MS, now, 12);
  }

  /** Level, worn gear, forge tiers and enchantments, read from the server's own records. */
  async statsOf(playerId: number): Promise<DuelStats> {
    const [player, { items: catalog }, gear, broken, forged, enchantments] = await Promise.all([
      this.players.load(playerId), this.content.get(), this.items.load(playerId), this.items.broken(playerId),
      this.forge.forged(playerId), this.enchantments.active(playerId),
    ]);
    return fighterStats({ player, catalog, gear, broken, forged, enchantments });
  }

  /** Throws with a code the game can show when these two can't fight a ranked duel now. */
  async checkPair(challengerId: number, opponentId: number, challengerLevel: number, opponentLevel: number) {
    if (challengerId === opponentId) throw new AppError("You can't duel yourself", 422, "DUEL_SELF");
    if (bracketOfLevel(challengerLevel).key !== bracketOfLevel(opponentLevel).key) {
      throw new AppError("Ranked duels are between characters in the same level range", 422, "DUEL_LEVEL_RANGE");
    }
    assertUnlocked({ level: Math.min(challengerLevel, opponentLevel) }, "duel");
    const since = gameDayStart(this.now());
    const [mine, theirs, together] = await Promise.all([
      this.duels.countSince(challengerId, since), this.duels.countSince(opponentId, since), this.duels.countPairSince(challengerId, opponentId, since),
    ]);
    if (mine >= DUEL_RULES.dailyLimit) {
      throw new AppError("No ranked duels left today", 422, "DUEL_DAILY_LIMIT");
    }
    if (theirs >= DUEL_RULES.dailyLimit) {
      throw new AppError("The other character has no ranked duels left today", 422, "DUEL_OPPONENT_LIMIT");
    }
    if (together >= DUEL_RULES.samePairDaily) {
      throw new AppError("You already dueled this character enough today", 422, "DUEL_PAIR_LIMIT");
    }
  }

  /** Throws when this character fought every ranked duel of the day. */
  async checkDailyLimit(playerId: number) {
    if (await this.duels.countSince(playerId, gameDayStart(this.now())) >= DUEL_RULES.dailyLimit) {
      throw new AppError("No ranked duels left today", 422, "DUEL_DAILY_LIMIT");
    }
  }

  /** The numbers of both characters; throws when they can't fight each other now. */
  async prepare(challengerId: number, opponentId: number): Promise<[DuelStats, DuelStats]> {
    const [a, b] = await Promise.all([this.statsOf(challengerId), this.statsOf(opponentId)]);
    await this.checkPair(challengerId, opponentId, a.level, b.level);
    return [a, b];
  }

  /** Fights a ranked duel the challenged character accepted, saves it and pays the winner. */
  async fight(challengerId: number, opponentId: number) {
    const [a, b] = await this.prepare(challengerId, opponentId);
    const fight = simulateDuel(a, b, this.roll);
    const paid = await this.settle(a, b, fight, fight.turns.length, { turns: fight.turns });
    return { ...paid, turns: fight.turns, healthLeft: fight.healthLeft };
  }

  /** Saves a fight the two played in the arena and pays the winner, as any ranked duel. */
  async settleArena(a: DuelStats, b: DuelStats, result: DuelOutcome & { seconds: number; reason: string }) {
    const hits = result.totals[0].hits + result.totals[1].hits;
    return this.settle(a, b, result, hits, { arena: { seconds: result.seconds, reason: result.reason } });
  }

  private async settle(a: DuelStats, b: DuelStats, outcome: DuelOutcome, turns: number, detail: unknown) {
    const side = (s: DuelStats, i: 0 | 1) => ({
      level: s.level, health: s.health, healthLost: s.health - outcome.healthLeft[i],
      attack: s.attack, defense: s.defense,
      totalDamage: outcome.totals[i].damage, criticalHits: outcome.totals[i].crits,
      averageDamage: outcome.totals[i].hits ? Math.round((outcome.totals[i].damage / outcome.totals[i].hits) * 10) / 10 : 0,
    });
    const record: DuelRecord = {
      attackerId: a.playerId, defenderId: b.playerId, winner: outcome.winner, at: new Date(this.now()),
      attacker: side(a, 0), defender: side(b, 1), turns, detail,
    };
    const winnerId = outcome.winner === 1 ? a.playerId : outcome.winner === 2 ? b.playerId : null;
    const { id, goldBalance } = await this.uow.run(async () => {
      const id = await this.duels.insert(record);
      const goldBalance = winnerId === null ? null : await this.gold.grant(winnerId, DUEL_RULES.winGold, "duel", `duel:${id}`);
      return { id, goldBalance };
    });
    this.tables.clear();
    const pub = (s: DuelStats) => ({ id: s.playerId, name: s.name, level: s.level, vocation: s.vocation, health: s.health, attack: s.attack, defense: s.defense });
    return {
      id, winner: outcome.winner, winnerId, challenger: pub(a), opponent: pub(b),
      goldGained: winnerId !== null ? DUEL_RULES.winGold : 0, goldBalance,
      points: { win: DUEL_POINTS.win, draw: DUEL_POINTS.draw },
    };
  }

  async table(season?: string) {
    const s = seasonOf(this.now(), season);
    return { season: s.key, endsAt: s.to.toISOString(), rules: DUEL_RULES, items: (await this.standings(s)).slice(0, DUEL_RULES.tableSize) };
  }

  private standings(s: ReturnType<typeof seasonOf>) {
    return this.tables.get(s.key, () => this.duels.standings(s.from, s.to));
  }

  /** The character's place this season, duels left today and the latest duels. */
  async mine(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const s = seasonOf(this.now());
    const [table, used, history] = await Promise.all([
      this.standings(s), this.duels.countSince(playerId, gameDayStart(this.now())), this.duels.history(playerId, 10),
    ]);
    const place = table.findIndex((line) => line.playerId === playerId);
    return {
      season: s.key,
      position: place < 0 ? null : place + 1,
      standing: table[place] ?? null,
      duelsLeftToday: Math.max(0, DUEL_RULES.dailyLimit - used),
      history,
    };
  }
}
