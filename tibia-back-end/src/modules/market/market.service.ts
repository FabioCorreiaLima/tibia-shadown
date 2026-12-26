import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import { DAY_MS } from "../../shared/game-day.js";
import type { ContentService } from "../content/content.service.js";
import type { GemService } from "../gems/gem.service.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import { assertUnlocked } from "../players/unlock-rules.js";
import { VIP_RULES } from "../vip/vip-rules.js";
import type { VipService } from "../vip/vip.service.js";
import type { MarketCurrency, MarketFilter, MarketListing, MarketRepository, TakenListing } from "./market.repository.js";

/** The player market's numbers. Prices are for the whole offer, in the gold or gems the seller chose. */
export const MARKET_RULES = {
  /** The VIP has VIP_RULES.marketListings. */
  maxListings: 10,
  minPrice: 2,
  /** Above what a merchant pays for the dearest item. */
  maxPrice: 1_000_000,
  maxQuantity: 100,
  currencies: ["gold", "gems"] as const,
  /** Share of the price the market keeps from the seller (at least 1 gold or gem). */
  feePercent: 5,
  /** An offer stays on sale this many days; after that only its seller sees it, to take it back. */
  days: 7,
} as const;

const GONE = { message: "This offer is no longer on sale", code: "LISTING_GONE" };

export const marketFee = (price: number) => Math.max(1, Math.ceil((price * MARKET_RULES.feePercent) / 100));

/** What a player looks for; the kind and the vocation are of the item. */
type MarketSearch = Omit<MarketFilter, "itemKeys" | "since"> & { type?: string; vocation?: string };

export class MarketService {
  constructor(
    private readonly market: MarketRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    private readonly gold: GoldService,
    private readonly items: PlayerItemsService,
    private readonly content: ContentService,
    private readonly vip: Pick<VipService, "isActive">,
    /** Each sale, purchase and cancel is one transaction: all of it happens or none. */
    private readonly uow: UnitOfWork,
    private readonly clock: () => number = Date.now,
  ) {}

  private expired(l: MarketListing) {
    return l.createdAt < this.oldest();
  }

  /** Offers from before this are off the market. */
  private oldest() {
    return new Date(this.clock() - MARKET_RULES.days * DAY_MS);
  }

  /** Offers still on sale, newest first; of one kind of item, or of what a vocation wears. */
  async list({ type, vocation, ...filter }: MarketSearch) {
    const itemKeys = type || vocation ? await this.keysOf(type, vocation) : undefined;
    const page = await this.market.list({ ...filter, itemKeys, since: this.oldest() });
    return { ...page, rules: MARKET_RULES };
  }

  private async keysOf(type?: string, vocation?: string): Promise<string[]> {
    return Object.entries((await this.content.get()).items)
      .filter(([, item]) => !type || item.type === type)
      .filter(([, item]) => !vocation || (item.slot !== "" && (item.vocations.length === 0 || item.vocations.includes(vocation))))
      .map(([key]) => key);
  }

  async mine(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const listings = await this.market.bySeller(playerId);
    return { rules: { ...MARKET_RULES, maxListings: await this.maxListings(playerId) }, listings: listings.map((l) => ({ ...l, expired: this.expired(l) })) };
  }

  /**
   * Puts an item on sale: it leaves the seller's bag on the server while the
   * offer stands. Taking the item and making the offer are one transaction.
   */
  async sell(accountId: number, playerId: number, offer: { item: string; quantity: number; price: number; currency?: MarketCurrency; index?: number }) {
    assertUnlocked(await this.players.getOwned(accountId, playerId), "market");
    const currency = offer.currency ?? "gems";
    const item = (await this.content.get()).items[offer.item];
    if (!item) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
    const stackable = (item.stack ?? 1) > 1;
    if (offer.quantity > (stackable ? Math.min(item.stack!, MARKET_RULES.maxQuantity) : 1)) {
      throw new AppError("Too many of this item in one offer", 422, "INVALID_QUANTITY");
    }
    return this.uow.run(async () => {
      // Taking the item first locks the seller's bag, so two offers at once
      // from the same seller are counted one after the other.
      const { items: bag, piece } = await this.items.takeForSale(playerId, offer.item, offer.quantity, offer.index);
      const most = await this.maxListings(playerId);
      if ((await this.market.bySeller(playerId)).length >= most) {
        throw new AppError(`At most ${most} offers at a time`, 422, "TOO_MANY_LISTINGS");
      }
      const listing = await this.market.create({ sellerId: playerId, itemKey: offer.item, quantity: offer.quantity, price: offer.price, currency, stackable, quality: piece?.quality });
      if (!listing) throw new AppError("Unknown item", 404, "ITEM_NOT_FOUND");
      return { listing, fee: marketFee(offer.price), items: bag };
    });
  }

  private async maxListings(playerId: number) {
    return (await this.vip.isActive(playerId)) ? VIP_RULES.marketListings : MARKET_RULES.maxListings;
  }

  /**
   * Buys a whole offer: the buyer pays, the seller gets the price minus the
   * fee, the sale is logged and the item goes into the buyer's bag, all in one
   * transaction. Only one buyer can take an offer; a repeated request finds it
   * gone and changes nothing.
   */
  async buy(accountId: number, playerId: number, listingId: number) {
    assertUnlocked(await this.players.getOwned(accountId, playerId), "market");
    const listing = await this.market.find(listingId);
    if (!listing || this.expired(listing) || !listing.itemKey) throw new AppError(GONE.message, 404, GONE.code);
    if (listing.sellerId === playerId) throw new AppError("This offer is yours", 422, "OWN_LISTING");
    const inGold = listing.currency === "gold";
    // Early answer for a full bag; the transaction checks it again.
    await this.items.assertFits(playerId, [{ id: listing.itemKey, qty: listing.quantity }]);
    if (!inGold) {
      await this.gems.ensureWelcome(playerId);
      await this.gems.ensureWelcome(listing.sellerId);
    }
    return this.uow.run(async () => {
      const taken = await this.market.take(listingId);
      if (!taken) throw new AppError(GONE.message, 409, GONE.code);
      const balance = await this.payOver(playerId, taken);
      await this.market.logSale({ itemId: taken.itemId, quantity: taken.quantity, price: taken.price, currency: taken.currency, buyerId: playerId, sellerId: taken.sellerId });
      const bag = await this.items.give(playerId, [{ id: taken.itemKey!, qty: taken.quantity, quality: taken.quality }]);
      return { itemKey: taken.itemKey, quantity: taken.quantity, spent: taken.price, currency: taken.currency, ...(inGold ? { gold: balance } : { gems: balance }), items: bag };
    });
  }

  /**
   * The buyer pays the offer and the seller gets the price minus the fee;
   * returns what the buyer has left. The wallets are locked in the order of the
   * characters' ids, so two players buying from each other at once never wait
   * on each other.
   */
  private async payOver(buyerId: number, { id, sellerId, price, currency }: TakenListing): Promise<number> {
    const ref = String(id);
    const earned = price - marketFee(price);
    const pay = () => currency === "gold"
      ? this.gold.spend(buyerId, price, "market_buy", ref, "This offer")
      : this.gems.spend(buyerId, price, "market_buy", ref, "This offer", GONE);
    const earn = () => currency === "gold"
      ? this.gold.grant(sellerId, earned, "market_sale", ref)
      : this.gems.reward(sellerId, earned, "market_sale", ref);
    if (buyerId > sellerId) {
      await earn();
      return pay();
    }
    const balance = await pay();
    await earn();
    return balance;
  }

  /** Takes the seller's offer off the market; the item goes back into the bag in the same transaction. */
  async cancel(accountId: number, playerId: number, listingId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.uow.run(async () => {
      const taken = await this.market.takeBack(listingId, playerId);
      if (!taken) throw new AppError(GONE.message, 404, GONE.code);
      // A full bag throws here and the offer stays on the market.
      const bag = taken.itemKey ? await this.items.give(playerId, [{ id: taken.itemKey, qty: taken.quantity, quality: taken.quality }]) : undefined;
      return { itemKey: taken.itemKey, quantity: taken.quantity, items: bag };
    });
  }
}
