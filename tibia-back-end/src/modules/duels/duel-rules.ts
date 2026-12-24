import { AppError } from "../../shared/errors.js";
import { GAME_DAY_OFFSET_HOURS, gameDay, HOUR_MS } from "../../shared/game-day.js";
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
