import type { Page, Pagination } from "../../shared/http/pagination.js";
import type { ItemSummary } from "../items/item.repository.js";

/** One offer on the player market (home_marketitem). */
export interface MarketListing {
  id: number;
  item: ItemSummary;
  quantity: number;
  price: number;
  stackable: boolean;
  sellerId: number;
  sellerName: string;
  createdAt: Date;
  bonus: { attack: number; defense: number; magic: number; slots: number };
}

export interface MarketFilter extends Pagination {
  itemId?: number;
  search?: string;
}

export interface MarketRepository {
  list(filter: MarketFilter): Promise<Page<MarketListing>>;
}
