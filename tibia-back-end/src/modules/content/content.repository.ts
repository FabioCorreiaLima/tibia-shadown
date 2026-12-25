/**
 * Game content kept in the home_* tables and sent to the game by /content.
 * Items keep the shape the game already reads (the old items.json), so the
 * game code that uses them does not change.
 */
export interface ContentItem {
  name: string;
  type: string;
  slot: string;
  rarity: string;
  level: number;
  vocations: string[];
  price: number;
  sell: number;
  desc: string;
  attack?: number;
  defense?: number;
  armor?: number;
  damage?: string;
  element?: string;
  range?: number;
  hands?: number;
  bonus?: string;
  effect?: string;
  stack?: number;
  /** Durability of a new copy; missing when the item never wears. */
  durability?: number;
  /** Stage keys where this item drops after a won hunt (materials). */
  drops_in?: string[];
  /** How many enchantments the item can take (home_item.imbuing_slots). */
  imbuement_slots?: number;
  /** Protection text of the item sheet, such as "5 %" (home_item.protecao). */
  protection?: string;
  /** Percent of each element's damage the piece takes off; below zero it adds (home_item.protecao_elementos, migration 051). */
  protects?: Record<string, number>;
  /** Movement speed the item adds (home_item.equipment_movement_speed_to_travel). */
  speed?: number;
  /** The item sheet's "dust" value (home_item.dust, migration 025). */
  dust?: number;
}

export interface ContentMerchant {
  name: string;
  items: string[];
}

/** home_spells.vocation of the spells every vocation has. */
export const EVERY_VOCATION = "all";

/** A vocation of the game: its stats and the keys of its spells, in the order it lists them. */
export interface ContentVocation {
  name: string;
  description: string;
  max_health: number;
  max_mana: number;
  mana_regeneration: number;
  movement_speed: number;
  defense: number;
  spells: string[];
}

/**
 * A spell. The names are the ones of the game's SpellData, so the game can fill
 * a SpellData straight from it. cast_type and element are the enum names in
 * lower case ("target", "fire"...).
 */
export interface ContentSpell {
  spell_name: string;
  display_name: string;
  /** Game key of the vocation that owns the spell, or EVERY_VOCATION. */
  vocation: string;
  mana_cost: number;
  cooldown: number;
  damage: number;
  heal_amount: number;
  level_required: number;
  cast_type: string;
  element: string;
  duration: number;
  area_radius: number;
  projectile_speed: number;
  damage_buff_multiplier: number;
  defense_buff: number;
  speed_buff_multiplier: number;
  taunt_targets: boolean;
  support_target_group: string;
  unlocked_by_default: boolean;
  orbit: boolean;
  /** Name of the icon image; the picture itself stays in the game. */
  icon: string;
}

/** A node of the talent tree, in the shape of data/talents/talent_tree.json. */
export interface ContentTalentNode {
  id: string;
  title: string;
  desc: string;
  col: number;
  row: number;
  /** Id of the node needed first; empty for the first node. */
  parent: string;
  level: number;
  cost: number;
  branch: string;
  bonus: Record<string, number>;
}

/** Size of the talent tree and how many levels give one talent point. */
export interface ContentTalentTree {
  columns: number;
  rows: number;
  points_per_levels: number;
}

export interface ContentTalents extends ContentTalentTree {
  nodes: ContentTalentNode[];
}

export interface GameContent {
  version: number;
  items: Record<string, ContentItem>;
  merchants: Record<string, ContentMerchant>;
  vocations: Record<string, ContentVocation>;
  spells: Record<string, ContentSpell>;
  talents: ContentTalents;
}

export interface ContentRepository {
  /** Current content version; 0 when no content was loaded yet. */
  version(): Promise<number>;
  /** Items in the game's order, keyed by the game's item key. */
  items(): Promise<Array<[string, ContentItem]>>;
  merchants(): Promise<Array<[string, ContentMerchant]>>;
  /** The game's vocations, without their spell lists (the service adds them). */
  vocations(): Promise<Array<[string, Omit<ContentVocation, "spells">]>>;
  /** The spells of all vocations, in the order each vocation lists them. */
  spells(): Promise<Array<[string, ContentSpell]>>;
  /** The talent tree's size and points per level; null before it is in the database. */
  talentTree(): Promise<ContentTalentTree | null>;
  /** The talent nodes, in the order of the tree. */
  talents(): Promise<ContentTalentNode[]>;
}
