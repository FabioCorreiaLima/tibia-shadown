import { NoopUnitOfWork, type Transaction, type UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { ContentService } from "../content/content.service.js";
import type { GemService } from "../gems/gem.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { MarketCurrency, MarketFilter, MarketListing, MarketRepository } from "./market.repository.js";

/** The player market's numbers. Prices are for the whole offer, in the gold or gems the seller chose. */
export const MARKET_RULES = {
  maxListings: 10,
  minPrice: 2,
  maxPrice: 100_000,
  maxQuantity: 100,
  currencies: ["gold", "gems"] as const,
  /** Share of the price the market keeps from the seller (at least 1 gold or gem). */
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
    private readonly gold?: GoldService,
    private readonly items?: PlayerItemsService,
    /** Each sale, purchase and cancel is one transaction: all of it happens or none. */
    private readonly uow: UnitOfWork = new NoopUnitOfWork(),
  ) {}

  private requireItems() {
    if (!this.items) throw new AppError("Items are not available", 503, "ITEMS_UNAVAILABLE");
    return this.items;
  }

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

  /**
   * Puts an item on sale: it leaves the seller's bag on the server while the
   * offer stands. Taking the item and making the offer are one transaction.
   */
  async sell(accountId: number, playerId: number, offer: { item: string; quantity: number; price: number; currency?: MarketCurrency }) {
    await this.players.getOwned(accountId, playerId);
    const currency = offer.currency ?? "gems";
    if (currency === "gold" && !this.gold) throw new AppError("Gold offers are not available", 503, "GOLD_UNAVAILABLE");
    const item = (await this.content.get()).items[offer.item];
    if (!item) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
    const stackable = (item.stack ?? 1) > 1;
    if (offer.quantity > (stackable ? Math.min(item.stack!, MARKET_RULES.maxQuantity) : 1)) {
      throw new AppError("Too many of this item in one offer", 422, "INVALID_QUANTITY");
    }
    const items = this.requireItems();
    const wanted = [{ id: offer.item, qty: offer.quantity }];
    return this.uow.run(async (tx) => {
      // Taking the item first locks the seller's bag, so two offers at once
      // from the same seller are counted one after the other.
      const bag = await items.take(playerId, wanted, tx);
      if ((await this.market.bySeller(playerId, tx)).length >= MARKET_RULES.maxListings) {
        throw new AppError(`At most ${MARKET_RULES.maxListings} offers at a time`, 422, "TOO_MANY_LISTINGS");
      }
      const listing = await this.market.create({ sellerId: playerId, itemKey: offer.item, quantity: offer.quantity, price: offer.price, currency, stackable }, tx);
      if (!listing) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
      return { listing, fee: marketFee(offer.price), items: bag };
    });
  }

  /**
   * Buys a whole offer: the buyer pays, the seller gets the price minus the
   * fee, the sale is logged and the item goes into the buyer's bag, all in one
   * transaction. Only one buyer can take an offer; a repeated request finds it
   * gone and changes nothing.
   */
  async buy(accountId: number, playerId: number, listingId: number) {
    await this.players.getOwned(accountId, playerId);
    const listing = await this.market.find(listingId);
    if (!listing || this.expired(listing) || !listing.itemKey) throw new AppError("This offer is no longer on sale", 404, "LISTING_GONE");
    if (listing.sellerId === playerId) throw new AppError("This offer is yours", 422, "OWN_LISTING");
    const ref = String(listingId);
    const inGold = listing.currency === "gold";
    if (inGold && !this.gold) throw new AppError("Gold offers are not available", 503, "GOLD_UNAVAILABLE");
    const items = this.requireItems();
    // Early answer for a full bag; the transaction checks it again.
    await items.assertFits(playerId, [{ id: listing.itemKey, qty: listing.quantity }]);
    if (!inGold) {
      await this.gems.ensureWelcome(playerId);
      await this.gems.ensureWelcome(listing.sellerId);
    }
    return this.uow.run(async (tx) => {
      const taken = await this.market.take(listingId, tx);
      if (!taken) throw new AppError("This offer is no longer on sale", 409, "LISTING_GONE");
      const earned = taken.price - marketFee(taken.price);
      // Both wallets are locked in the order of the characters' ids, so two
      // players buying from each other at once never wait on each other.
      let balance = 0;
      const pay = async () => {
        balance = inGold
          ? await this.gold!.spend(playerId, taken.price, "market_buy", ref, "This offer", tx)
          : await this.gems.spendMarket(playerId, taken.price, ref, tx);
      };
      const earn = async () => {
        if (inGold) await this.gold!.grant(taken.sellerId, earned, "market_sale", ref, tx);
        else await this.gems.payMarketSale(taken.sellerId, earned, ref, tx);
      };
      if (playerId < taken.sellerId) {
        await pay();
        await earn();
      } else {
        await earn();
        await pay();
      }
      await this.market.logSale({ itemId: taken.itemId, quantity: taken.quantity, price: taken.price, currency: taken.currency, buyerId: playerId, sellerId: taken.sellerId }, tx);
      const bag = await items.give(playerId, [{ id: taken.itemKey!, qty: taken.quantity }], tx);
      return { itemKey: taken.itemKey, quantity: taken.quantity, spent: taken.price, currency: taken.currency, ...(inGold ? { gold: balance } : { gems: balance }), items: bag };
    });
  }

  /** Takes the seller's offer off the market; the item goes back into the bag in the same transaction. */
  async cancel(accountId: number, playerId: number, listingId: number) {
    await this.players.getOwned(accountId, playerId);
    const items = this.requireItems();
    return this.uow.run(async (tx: Transaction) => {
      const taken = await this.market.takeBack(listingId, playerId, tx);
      if (!taken) throw new AppError("This offer is no longer on sale", 404, "LISTING_GONE");
      // A full bag throws here and the offer stays on the market.
      const bag = taken.itemKey ? await items.give(playerId, [{ id: taken.itemKey, qty: taken.quantity }], tx) : undefined;
      return { itemKey: taken.itemKey, quantity: taken.quantity, items: bag };
    });
  }
}
