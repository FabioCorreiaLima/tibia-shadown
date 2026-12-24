import type { Ground } from "./movement.js";

/**
 * The live arena: two characters walk, dodge and cast, and the server decides
 * every hit. The game receives the map and the spells when a fight starts, so
 * these numbers live only here. Spell names are the ones of the Godot project
 * (abilities/spells/<vocation>), which has their icons and effects.
 */
export type ArenaSpell = {
  key: string;
  /** Milliseconds before it can be cast again. */
  cooldown: number;
  /** What the gear of the opponent may protect from; the basic attack has the weapon's. */
  element?: string;
} & (
  /** Hits at once when the opponent is within `range`. */
  | { kind: "strike"; range: number; power: number }
  /** Flies to where the opponent stood; who steps aside is not hit. */
  | { kind: "bolt"; range: number; speed: number; power: number }
  /** Hits everything around the caster at once. */
  | { kind: "burst"; radius: number; power: number }
  /** Marks where the opponent stood and explodes after `delay`. */
  | { kind: "mark"; range: number; radius: number; delay: number; power: number }
  /** Gives back a share of the full health. */
  | { kind: "heal"; share: number }
  /** Takes away a share of the damage received for a while. */
  | { kind: "guard"; share: number; duration: number }
);

const ATTACK = "attack";
const bolt = (key: string, power: number, cooldown: number, speed = 260, element?: string): ArenaSpell => ({ key, element, kind: "bolt", power, cooldown, speed, range: 320 });
const burst = (key: string, power: number, cooldown: number, radius: number, element: string): ArenaSpell => ({ key, element, kind: "burst", power, cooldown, radius });
const mark = (key: string, power: number, cooldown: number, radius: number, element: string): ArenaSpell => ({ key, element, kind: "mark", power, cooldown, radius, range: 300, delay: 900 });
const heal = (key: string, share: number, cooldown: number): ArenaSpell => ({ key, kind: "heal", share, cooldown });
const guard = (key: string, share: number, duration: number, cooldown: number): ArenaSpell => ({ key, kind: "guard", share, duration, cooldown });

/** The basic attack comes first; every level fights with the same spells. */
const SPELLS: Record<string, readonly ArenaSpell[]> = {
  knight: [
    { key: ATTACK, kind: "strike", power: 0.7, cooldown: 700, range: 58 },
    bolt("exori hur", 0.9, 4_000, 300, "physical"), burst("exori", 1.3, 5_000, 90, "physical"), guard("utamo tempo", 0.5, 4_000, 14_000), heal("exura ico", 0.15, 12_000),
  ],
  paladin: [
    bolt(ATTACK, 0.6, 800, 300),
    bolt("exori san", 1.1, 4_000, 280, "holy"), burst("exori mas san", 1, 6_000, 90, "holy"), mark("exevo tempo mas san", 1.6, 9_000, 90, "holy"), heal("exura san", 0.15, 12_000),
  ],
  sorcerer: [
    bolt(ATTACK, 0.6, 800),
    bolt("exori flam", 1.2, 4_000, 260, "fire"), mark("exevo gran mas flam", 1.8, 9_000, 95, "fire"), guard("utamo vita", 0.5, 4_000, 14_000), heal("exura vita", 0.12, 12_000),
  ],
  druid: [
    bolt(ATTACK, 0.6, 800),
    bolt("exori frigo", 1.1, 4_000, 260, "ice"), burst("exevo tera hur", 1.1, 6_000, 95, "earth"), mark("exevo gran mas frigo", 1.5, 9_000, 95, "ice"), heal("exura sio", 0.2, 12_000),
  ],
};

/** Taller than wide, so the whole arena fits a phone held upright. Everything sits on 16 px tiles. */
const EDGE = 16;
const WIDTH = 416;
const HEIGHT = 512;

export const ARENA_RULES = {
  ground: {
    width: WIDTH, height: HEIGHT,
    walls: [
      [0, 0, WIDTH, EDGE * 4], [0, HEIGHT - EDGE, WIDTH, EDGE], [0, 0, EDGE, HEIGHT], [WIDTH - EDGE, 0, EDGE, HEIGHT],
      [112, 176, 32, 32], [272, 176, 32, 32], [112, 352, 32, 32], [272, 352, 32, 32],
    ],
    /** A little over `walkSpeed`: nobody runs faster than the other. */
    maxSpeed: 125,
    moveSlack: 24,
  } satisfies Ground as Ground,
  spawns: [[208, 456], [208, 120]] as const,
  /** Both walk at the same speed, whatever they wear. */
  walkSpeed: 100,
  countdownMs: 5_000,
  fightMs: 120_000,
  /** How many times the health of a duel, so a fight takes a while. */
  healthFactor: 2.5,
  /** How close a flying spell must pass to hit, in pixels. */
  boltRadius: 18,
  critPercent: 8,
  critMultiplier: 1.5,
} as const;

export type ArenaRules = typeof ARENA_RULES;

/** The basic attack and the four spells of a vocation. */
export function arenaSpells(vocation: string): readonly ArenaSpell[] {
  return SPELLS[vocation.toLowerCase()] ?? SPELLS.knight!;
}
