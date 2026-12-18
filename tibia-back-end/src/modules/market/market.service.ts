import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { GemService } from "../gems/gem.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { MarketFilter, MarketListing, MarketRepository } from "./market.repository.js";

/** The player market's numbers. Prices are in gems, for the whole offer. */
export const MARKET_RULES = {
  maxListings: 10,
  minPrice: 2,
  maxPrice: 100_000,
  maxQuantity: 100,
  /** Share of the price the market keeps from the seller (at least 1 gem). */
  feePercent: 5,
  /** An offer stays on sale this many days; after that only its seller sees it, to take it back. */
  days: 7,
} as const;

const DAY_MS = 86_400_000;

export const marketFee = (price: number) => Math.max(1, Math.ceil((price * MARKET_RULES.feePercent) / 100));

export class MarketService {
  constructor(
    private readonly market: MarketRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    private readonly content: ContentService,
    private readonly clock: () => number = Date.now,
  ) {}

  private expired(l: MarketListing) {
    return l.createdAt.getTime() < this.clock() - MARKET_RULES.days * DAY_MS;
  }

  /** Offers still on sale, newest first. */
  async list(filter: MarketFilter) {
    const page = await this.market.list({ ...filter, since: new Date(this.clock() - MARKET_RULES.days * DAY_MS) });
    return { ...page, rules: MARKET_RULES };
  }

  async mine(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const listings = await this.market.bySeller(playerId);
    return { rules: MARKET_RULES, listings: listings.map((l) => ({ ...l, expired: this.expired(l) })) };
  }

  /** Puts an item on sale. The game takes it out of the bag once this answers. */
  async sell(accountId: number, playerId: number, offer: { item: string; quantity: number; price: number }) {
    await this.players.getOwned(accountId, playerId);
    const item = (await this.content.get()).items[offer.item];
    if (!item) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
    const stackable = (item.stack ?? 1) > 1;
    if (offer.quantity > (stackable ? Math.min(item.stack!, MARKET_RULES.maxQuantity) : 1)) {
      throw new AppError("Too many of this item in one offer", 422, "INVALID_QUANTITY");
    }
    if ((await this.market.bySeller(playerId)).length >= MARKET_RULES.maxListings) {
      throw new AppError(`At most ${MARKET_RULES.maxListings} offers at a time`, 422, "TOO_MANY_LISTINGS");
    }
    const listing = await this.market.create({ sellerId: playerId, itemKey: offer.item, quantity: offer.quantity, price: offer.price, stackable });
    if (!listing) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
    return { listing, fee: marketFee(offer.price) };
  }

  /** Buys a whole offer: the buyer pays, the seller gets the price minus the fee. */
  async buy(accountId: number, playerId: number, listingId: number) {
    await this.players.getOwned(accountId, playerId);
    const listing = await this.market.find(listingId);
    if (!listing || this.expired(listing) || !listing.itemKey) throw new AppError("This offer is no longer on sale", 404, "LISTING_GONE");
    if (listing.sellerId === playerId) throw new AppError("This offer is yours", 422, "OWN_LISTING");
    const ref = String(listingId);
    const paid = await this.gems.spendMarket(playerId, listing.price, ref);
    const taken = await this.market.take(listingId);
    if (!taken) {
      // Someone else bought it between the look and the payment.
      await this.gems.refundMarket(playerId, listing.price, ref);
      throw new AppError("This offer is no longer on sale", 409, "LISTING_GONE");
    }
    await this.gems.payMarketSale(taken.sellerId, taken.price - marketFee(taken.price), ref);
    await this.market.logSale({ itemId: taken.itemId, quantity: taken.quantity, price: taken.price, buyerId: playerId, sellerId: taken.sellerId });
    return { itemKey: taken.itemKey, quantity: taken.quantity, spent: taken.price, gems: paid };
  }

  /** Takes the seller's offer off the market. The game puts the item back in the bag. */
  async cancel(accountId: number, playerId: number, listingId: number) {
    await this.players.getOwned(accountId, playerId);
    const taken = await this.market.takeBack(listingId, playerId);
    if (!taken) throw new AppError("This offer is no longer on sale", 404, "LISTING_GONE");
    return { itemKey: taken.itemKey, quantity: taken.quantity };
  }
}
