import type { Page, Pagination } from "../../shared/http/pagination.js";
import type { Quality } from "../inventory/item-quality.js";

/** What an offer shows of its item. */
export interface ItemSummary {
  id: number;
  name: string;
  type: string;
  image: string | null;
}

/** What an offer is priced in. Offers made before gold existed are in gems. */
export type MarketCurrency = "gold" | "gems";

/** One offer on the player market (home_marketitem). `price` is for the whole offer, in `currency`. */
export interface MarketListing {
  id: number;
  item: ItemSummary;
  /** The game's key for the item (home_item.game_key); null for items the game doesn't know. */
  itemKey: string | null;
  quantity: number;
  price: number;
  currency: MarketCurrency;
  stackable: boolean;
  sellerId: number;
  sellerName: string;
  createdAt: Date;
  /** What makes the piece better than the ordinary item; missing on a common one. */
  quality?: Quality;
}

export interface MarketFilter extends Pagination {
  itemId?: number;
  search?: string;
  /** Only offers of these items. */
  itemKeys?: string[];
  /** Only offers made at or after this moment. */
  since?: Date;
}

export interface NewListing {
  sellerId: number;
  itemKey: string;
  quantity: number;
  price: number;
  currency: MarketCurrency;
  stackable: boolean;
  quality?: Quality;
}

/** What an offer held when it left the market (bought or taken back). */
export interface TakenListing {
  id: number;
  itemId: number;
  itemKey: string;
  quantity: number;
  price: number;
  currency: MarketCurrency;
  sellerId: number;
  quality?: Quality;
}

export interface MarketSale {
  itemId: number;
  quantity: number;
  price: number;
  currency: MarketCurrency;
  buyerId: number;
  sellerId: number;
}

export interface MarketRepository {
  list(filter: MarketFilter): Promise<Page<MarketListing>>;
  find(listingId: number): Promise<MarketListing | null>;
  bySeller(sellerId: number): Promise<MarketListing[]>;
  /** Null when no home_item has this game key. */
  create(listing: NewListing): Promise<MarketListing | null>;
  /** Removes the offer for a buyer; null when it is already gone. Only one caller gets it. */
  take(listingId: number): Promise<TakenListing | null>;
  /** Removes the seller's own offer; null when it is gone or belongs to someone else. */
  takeBack(listingId: number, sellerId: number): Promise<TakenListing | null>;
  logSale(sale: MarketSale): Promise<void>;
}
