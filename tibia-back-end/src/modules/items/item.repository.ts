import type { Page, Pagination } from "../../shared/http/pagination.js";

/** Short form of an item, used inside bags, shops and loot lists. */
export interface ItemSummary {
  id: number;
  name: string;
  type: string;
  image: string | null;
}

/** Full card of an item (home_item) for the shop and item details. */
export interface Item extends ItemSummary {
  typeName: string;
  description: string | null;
  levelToUse: number;
  priceToSell: number;
  priceToBuy: number;
  attack: number | null;
  defense: number | null;
  magic: number | null;
  slots: number | null;
  vocation: string | null;
  oneHanded: boolean;
  stackable: boolean;
  weight: number | null;
  tier: number | null;
}

export interface ItemFilter extends Pagination {
  type?: string;
  search?: string;
  vocation?: string;
}

export interface ItemRepository {
  list(filter: ItemFilter): Promise<Page<Item>>;
  findById(id: number): Promise<Item | null>;
  listTypes(): Promise<{ type: string; typeName: string; count: number }[]>;
}
