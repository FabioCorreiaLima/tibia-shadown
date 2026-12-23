/** One outfit of the catalog (home_outfit). */
export interface Outfit {
  key: string;
  title: string;
  priceGems: number;
  /** Color the clothes take on, as #rrggbb. */
  tint: string;
  /** How strongly the clothes take that color: 0 keeps the original colors. */
  strength: number;
  /** The only vocation that wears it ("knight"); null for every one. */
  vocation: string | null;
}

/** The outfit catalog, the outfits each character owns and the one each wears. */
export interface OutfitRepository {
  catalog(): Promise<Outfit[]>;
  owned(playerId: number): Promise<string[]>;
  /** Adds the outfit to the character; false when they already had it. */
  grant(playerId: number, key: string): Promise<boolean>;
  /** Saves the outfit the character wears ("" for the adventurer's outfit). */
  wear(playerId: number, key: string): Promise<void>;
  worn(playerId: number): Promise<string>;
}
