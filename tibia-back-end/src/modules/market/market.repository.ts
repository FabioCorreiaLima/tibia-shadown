import type { Transaction } from "../../database/unit-of-work.js";
import type { Page, Pagination } from "../../shared/http/pagination.js";
import type { ItemSummary } from "../items/item.repository.js";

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
  bonus: { attack: number; defense: number; magic: number; slots: number };
}

export interface MarketFilter extends Pagination {
  itemId?: number;
  search?: string;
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
}

export interface MarketSale {
  itemId: number;
  quantity: number;
  price: number;
  currency: MarketCurrency;
  buyerId: number;
  sellerId: number;
}

/** Every method that changes the market takes an optional `tx`, to be one step of a bigger change. */
export interface MarketRepository {
  list(filter: MarketFilter): Promise<Page<MarketListing>>;
  find(listingId: number): Promise<MarketListing | null>;
  bySeller(sellerId: number, tx?: Transaction): Promise<MarketListing[]>;
  /** Null when no home_item has this game key. */
  create(listing: NewListing, tx?: Transaction): Promise<MarketListing | null>;
  /** Removes the offer for a buyer; null when it is already gone. Only one caller gets it. */
  take(listingId: number, tx?: Transaction): Promise<TakenListing | null>;
  /** Removes the seller's own offer; null when it is gone or belongs to someone else. */
  takeBack(listingId: number, sellerId: number, tx?: Transaction): Promise<TakenListing | null>;
  logSale(sale: MarketSale, tx?: Transaction): Promise<void>;
}
