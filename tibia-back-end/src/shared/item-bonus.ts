import type { Quality } from "../modules/inventory/item-quality.js";

/**
 * The bonus_* columns the bag, gear and market tables of the site require. The
 * game uses attack and defense, for the better pieces (see item-quality.ts);
 * the others are always written as 0.
 */
const UNUSED = [
  "bonus_equipment_magic", "bonus_equipment_slots",
  "bonus_food_heal_amount", "bonus_food_mana_amount", "bonus_potion_attack_amount", "bonus_potion_defense_amount",
  "bonus_potion_effect_duration", "bonus_potion_heal_amount", "bonus_potion_mana_amount",
  "bonus_equipment_movement_speed_to_travel", "bonus_potion_magic_amount", "bonus_potion_movement_speed_to_travel_amount",
];

/** The columns of a piece's quality, then the ones the game doesn't use. */
export const PIECE_COLUMNS = ["rarity", "bonus_equipment_attack", "bonus_equipment_defense", ...UNUSED].join(", ");

/** The values for PIECE_COLUMNS, given the SQL of the first three. */
export function pieceValues(rarity: string, attack: string, defense: string): string {
  return [rarity, attack, defense, ...UNUSED.map(() => "0")].join(", ");
}

/** The quality of a piece as `pieceQuality` reads it, from the table with this alias. */
export const qualityColumns = (alias: string) =>
  `${alias}.rarity, ${alias}.bonus_equipment_attack as attack, ${alias}.bonus_equipment_defense as defense`;

export interface QualityRow { rarity: Quality["rarity"] | null; attack: number; defense: number }

/** A row without a rarity is an ordinary piece. */
export const pieceQuality = (r: QualityRow): Quality | undefined =>
  (r.rarity ? { rarity: r.rarity, attack: r.attack, defense: r.defense } : undefined);
