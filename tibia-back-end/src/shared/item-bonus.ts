/**
 * The bonus_* columns the bag, gear and market tables of the site require.
 * Items from the game never roll any, so they are always written as 0.
 */
const BONUS_COLUMNS = [
  "bonus_equipment_attack", "bonus_equipment_defense", "bonus_equipment_magic", "bonus_equipment_slots",
  "bonus_food_heal_amount", "bonus_food_mana_amount", "bonus_potion_attack_amount", "bonus_potion_defense_amount",
  "bonus_potion_effect_duration", "bonus_potion_heal_amount", "bonus_potion_mana_amount",
  "bonus_equipment_movement_speed_to_travel", "bonus_potion_magic_amount", "bonus_potion_movement_speed_to_travel_amount",
];
export const BONUS_LIST = BONUS_COLUMNS.join(", ");
export const BONUS_ZEROS = BONUS_COLUMNS.map(() => "0").join(", ");
