/** Gems a character put on sale for gold (home_marketitem, with the item 'gem'). */
export interface GemOffer {
  id: number;
  sellerId: number;
  sellerName: string;
  gems: number;
  /** For the whole offer. */
  gold: number;
}

export interface GemOfferRepository {
  /** The cheapest gems first; at most `limit` offers. */
  list(limit: number): Promise<GemOffer[]>;
  bySeller(sellerId: number): Promise<GemOffer[]>;
  /** Returns the new offer's id. */
  create(sellerId: number, gems: number, gold: number): Promise<number>;
  /** Removes an offer; null when it is gone. Only one caller gets it. */
  take(offerId: number): Promise<GemOffer | null>;
  /** Writes the sale down in the market's history. */
  logSale(offer: GemOffer, buyerId: number): Promise<void>;
}
