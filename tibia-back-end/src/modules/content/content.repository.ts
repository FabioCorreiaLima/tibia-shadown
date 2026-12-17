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
}

export interface ContentMerchant {
  name: string;
  items: string[];
}

export interface GameContent {
  version: number;
  items: Record<string, ContentItem>;
  merchants: Record<string, ContentMerchant>;
}

export interface ContentRepository {
  /** Current content version; 0 when no content was loaded yet. */
  version(): Promise<number>;
  /** Items in the game's order, keyed by the game's item key. */
  items(): Promise<Array<[string, ContentItem]>>;
  merchants(): Promise<Array<[string, ContentMerchant]>>;
}
