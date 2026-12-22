/**
 * One slice of a wheel; `chance` is in percent. Experience is a share of what
 * the character's level needs, so it is worth the same to everyone.
 */
export type RoulettePrize =
  | { kind: "gold" | "gems" | "dust"; amount: number; chance: number }
  | { kind: "experience"; levelShare: number; chance: number }
  | { kind: "item"; item: string; amount: number; chance: number };

export interface RouletteWheel {
  title: string;
  /** Gold paid for each spin. */
  cost: number;
  /** In the order they are drawn; the chances add up to 100. */
  prizes: readonly RoulettePrize[];
}

/**
 * The roulette takes gold out of the game: selling everything a wheel gives,
 * with what is inside the chests its keys open, is worth less than its spins
 * cost (tests/roulette.test.ts checks it). Mind that when changing a prize.
 */
export const ROULETTE_RULES = {
  /** For each character, all wheels together. The gems are why there is a limit. */
  spinsPerDay: 10,
  /** The least an experience prize gives, for the first levels. */
  minExperience: 5,
  wheels: {
    simple: {
      title: "Simples", cost: 200, prizes: [
        { kind: "gold", amount: 100, chance: 25 },
        { kind: "gems", amount: 3, chance: 12 },
        { kind: "dust", amount: 15, chance: 18 },
        { kind: "item", item: "chave_de_madeira", amount: 1, chance: 6 },
        { kind: "experience", levelShare: 0.15, chance: 18 },
        { kind: "gold", amount: 400, chance: 10 },
        { kind: "item", item: "potion_health", amount: 2, chance: 10 },
        { kind: "item", item: "chave_de_ferro", amount: 1, chance: 1 },
      ],
    },
    grand: {
      title: "Grande", cost: 2_000, prizes: [
        { kind: "gold", amount: 1_000, chance: 25 },
        { kind: "gems", amount: 10, chance: 12 },
        { kind: "dust", amount: 120, chance: 18 },
        { kind: "item", item: "chave_de_ferro", amount: 1, chance: 7 },
        { kind: "experience", levelShare: 0.4, chance: 18 },
        { kind: "gold", amount: 4_000, chance: 8 },
        { kind: "item", item: "potion_strong_health", amount: 3, chance: 10 },
        { kind: "item", item: "chave_de_bronze", amount: 1, chance: 2 },
      ],
    },
    royal: {
      title: "Real", cost: 20_000, prizes: [
        { kind: "gold", amount: 10_000, chance: 25 },
        { kind: "gems", amount: 25, chance: 12 },
        { kind: "dust", amount: 500, chance: 18 },
        { kind: "item", item: "chave_de_bronze", amount: 1, chance: 10 },
        { kind: "experience", levelShare: 1, chance: 18 },
        { kind: "gold", amount: 40_000, chance: 8 },
        { kind: "item", item: "chave_de_prata", amount: 1, chance: 7 },
        { kind: "item", item: "chave_de_ouro", amount: 1, chance: 2 },
      ],
    },
  } satisfies Record<string, RouletteWheel> as Record<string, RouletteWheel>,
} as const;

/** The slice where a roll from 0 to 99 stops. */
export function sliceAt(prizes: readonly RoulettePrize[], roll: number): number {
  let left = roll;
  const index = prizes.findIndex((p) => (left -= p.chance) < 0);
  return index < 0 ? prizes.length - 1 : index;
}
