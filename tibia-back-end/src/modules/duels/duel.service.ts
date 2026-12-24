import type { UnitOfWork } from "../../database/unit-of-work.js";
import { randomRoll, type Roll } from "../../shared/chance.js";
import { AppError } from "../../shared/errors.js";
import { GAME_DAY_OFFSET_HOURS, gameDay, gameDayStart, HOUR_MS } from "../../shared/game-day.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import type { ContentService } from "../content/content.service.js";
import type { EnchantmentService } from "../enchantments/enchantment.service.js";
import { ENCHANTMENT_RULES, type EnchantmentKind } from "../enchantments/enchantment-rules.js";
import type { ForgeService } from "../forge/forge.service.js";
import { forgedValue } from "../forge/forge-rules.js";
import type { GoldService } from "../gold/gold.service.js";
import { usesAmmo } from "../inventory/bag.js";
import { protectionOf, skillOf, weaponElement } from "../inventory/gear-effects.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { assertUnlocked } from "../players/unlock-rules.js";
import { bracketOfLevel } from "../ranking/ranking.service.js";
import type { DuelRecord, DuelRepository, DuelStanding } from "./duel.repository.js";
import { DUEL_POINTS } from "./duel.repository.js";

/** The numbers of ranked duels. The game only shows them; the server fights each duel. */
export const DUEL_RULES = {
  /** Seconds the challenged character has to answer. */
  inviteSeconds: 20,
  /** Ranked duels a character can fight in one game day (challenging or challenged). */
  dailyLimit: 10,
  /** Ranked duels between the same two characters in one game day. */
  samePairDaily: 3,
  maxTurns: 30,
  critPercent: 8,
  critMultiplier: 1.5,
  /**
   * Share of the gear's protection from an element that counts between players.
   * Whole, as against monsters, one lucky pair of elements decided most duels
   * (tests/balance.test.ts).
   */
  protectionShare: 0.25,
  /** Gold for the winner of a ranked duel. */
  winGold: 20,
  points: DUEL_POINTS,
  tableSize: 50,
  /**
   * Share of the other side's defense that is taken from a hit of each vocation:
   * armor stops spells less than arrows, and arrows less than blades. It makes up
   * for the armor and the shields that only knights have (tests/balance.test.ts).
   */
  blocked: { knight: 0.5, paladin: 0.45, sorcerer: 0.42, druid: 0.42 } as Record<string, number>,
} as const;

/** What a character brings to a duel, worked out on the server from level and worn gear. */
export interface DuelStats {
  playerId: number;
  name: string;
  level: number;
  vocation: string;
  health: number;
  attack: number;
  defense: number;
  /** The element of the basic attack: the weapon's, or the arrow's in a bow. */
  element: string;
  /** What the worn gear takes off each element: { fire: 0.12 }; below zero it adds. */
  protects: Record<string, number>;
}

export interface DuelTurn {
  /** 1 for the challenger, 2 for the challenged character. */
  by: 1 | 2;
  damage: number;
  crit: boolean;
  /** Health left on the side that was hit. */
  left: number;
}

export interface DuelTotals { damage: number; crits: number; hits: number }

/** How a duel ended, whoever fought it: the server by itself or the players in the arena. */
export interface DuelOutcome {
  winner: 1 | 2 | null;
  healthLeft: [number, number];
  /** What each side did. */
  totals: [DuelTotals, DuelTotals];
}

export interface DuelFight extends DuelOutcome {
  turns: DuelTurn[];
}

/** What the armor of the other side takes from each full hit of this fighter. */
export function blockedBy(attacker: DuelStats, defender: DuelStats): number {
  return defender.defense * (DUEL_RULES.blocked[attacker.vocation] ?? 0.5);
}

/** What the gear of the defender lets through of a hit of this element. */
export function throughProtection(defender: DuelStats, element: string): number {
  return 1 - (defender.protects[element] ?? 0) * DUEL_RULES.protectionShare;
}

/**
 * Fights a duel turn by turn. The lower level strikes first; on equal levels,
 * the challenged character does. Each hit is the attack times 0.85 to 1.15,
 * less what the other side's defense blocks and what the gear takes off
 * the element of the weapon, at least 1. After the last turn, the side
 * with more of its health left wins; the same share is a draw.
 */
export function simulateDuel(a: DuelStats, b: DuelStats, roll: (max: number) => number): DuelFight {
  const health: [number, number] = [a.health, b.health];
  const sides = [a, b] as const;
  const totals: DuelFight["totals"] = [{ damage: 0, crits: 0, hits: 0 }, { damage: 0, crits: 0, hits: 0 }];
  const turns: DuelTurn[] = [];
  let striker: 0 | 1 = a.level < b.level ? 0 : 1;
  for (let i = 0; i < DUEL_RULES.maxTurns; i++) {
    const me = sides[striker];
    const other = sides[1 - striker]!;
    const spread = 85 + roll(31);
    const crit = roll(100) < DUEL_RULES.critPercent;
    let damage = Math.max(1, Math.round(((me.attack * spread) / 100 - blockedBy(me, other)) * throughProtection(other, me.element)));
    if (crit) damage = Math.round(damage * DUEL_RULES.critMultiplier);
    const target = 1 - striker;
    damage = Math.min(damage, health[target]!);
    health[target] = health[target]! - damage;
    totals[striker].damage += damage;
    totals[striker].hits++;
    if (crit) totals[striker].crits++;
    turns.push({ by: (striker + 1) as 1 | 2, damage, crit, left: health[target]! });
    if (health[target]! <= 0) break;
    striker = target as 0 | 1;
  }
  let winner: 1 | 2 | null;
  if (health[1] <= 0) winner = 1;
  else if (health[0] <= 0) winner = 2;
  else {
    // Compare the share left without rounding: a.left/a.max against b.left/b.max.
    const diff = health[0] * b.health - health[1] * a.health;
    winner = diff > 0 ? 1 : diff < 0 ? 2 : null;
  }
  return { winner, turns, healthLeft: health, totals };
}

/** The season is the game's calendar month; returns its first moment and the next month's. */
export function seasonOf(now: number, season?: string) {
  const key = season ?? gameDay(now).slice(0, 7);
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(key)) throw new AppError("Unknown season", 422, "INVALID_SEASON");
  const [year, month] = key.split("-").map(Number) as [number, number];
  const offset = -GAME_DAY_OFFSET_HOURS * HOUR_MS;
  const from = new Date(Date.UTC(year, month - 1, 1) + offset);
  const to = new Date(Date.UTC(year, month, 1) + offset);
  return { key, from, to };
}

const averageOf = (text: string | undefined) => {
  const numbers = (text ?? "").match(/\d+/g)?.map(Number) ?? [];
  if (numbers.length === 0) return 0;
  return Math.round(numbers.reduce((s, n) => s + n, 0) / numbers.length);
};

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
    const [player, { items: catalog }, { equipment: worn, wornQuality }, broken, upgrades, enchantments] = await Promise.all([
      this.players.load(playerId), this.content.get(), this.items.load(playerId), this.items.broken(playerId),
      this.forge.forged(playerId), this.enchantments.active(playerId),
    ]);
    const forged = new Map(upgrades.map((f) => [f.itemKey, f.tier]));
    let attack = 10 + player.level * 2;
    let defense = 5 + player.level;
    // Every character is created with the same maximum, so the level has to count here as it does in attack and defense.
    let health = Math.max(player.healthMax, 150 + (player.level - 1) * 10);
    for (const [slot, key] of Object.entries(worn)) {
      const item = catalog[key];
      if (!item || slot === "ammo" || broken.has(key)) continue;
      const tier = forged.get(key);
      const quality = wornQuality?.[slot];
      // The arrow makes the blow of a bow, so it grows with the forge of the bow.
      const shot = slot === "weapon" && usesAmmo(key) ? catalog[worn.ammo ?? ""]?.attack ?? 0 : 0;
      attack += forgedValue((item.attack ?? 0) + shot, tier) + (quality?.attack ?? 0);
      defense += forgedValue(item.defense ?? 0, tier) + forgedValue(item.armor ?? 0, tier) + (quality?.defense ?? 0);
      if (slot === "weapon") attack += averageOf(item.damage);
      attack += skillOf(item);
    }
    const working = Object.fromEntries(Object.entries(worn).filter(([, key]) => !broken.has(key)));
    let damagePercent = 0;
    for (const e of enchantments) {
      const rule = ENCHANTMENT_RULES.kinds[e.kind as EnchantmentKind] as Record<string, unknown> | undefined;
      if (!rule || worn[String(rule.slot)] !== e.itemKey || broken.has(e.itemKey)) continue;
      damagePercent += Number(rule.damagePercent ?? 0);
      defense += Number(rule.defense ?? 0);
      health += Number(rule.maxHealth ?? 0);
    }
    attack = Math.round(attack * (1 + damagePercent / 100));
    return {
      playerId, name: player.name, level: player.level,
      vocation: (player.vocationName ?? "").toLowerCase(), health, attack, defense,
      element: weaponElement(working, catalog), protects: protectionOf(working, catalog),
    };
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
