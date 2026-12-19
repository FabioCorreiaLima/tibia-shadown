import type { Snapshottable } from "../../database/unit-of-work.js";
import type { Page } from "../../shared/http/pagination.js";
import type { MarketFilter, MarketListing, MarketRepository, MarketSale, NewListing, TakenListing } from "./market.repository.js";

/** In-memory version for tests. Item ids are made up per game key; seller names come from `names`. */
export class InMemoryMarketRepository implements MarketRepository, Snapshottable {
  private readonly listings = new Map<number, MarketListing>();
  private readonly itemIds = new Map<string, number>();
  readonly sales: MarketSale[] = [];
  private nextId = 1;

  constructor(private readonly names: (playerId: number) => Promise<string> = async (id) => `#${id}`, private readonly clock: () => number = Date.now) {}

  snapshot() {
    const listings = new Map([...this.listings].map(([id, l]) => [id, { ...l }]));
    const sales = this.sales.length;
    const nextId = this.nextId;
    return () => {
      this.listings.clear();
      for (const [id, l] of listings) this.listings.set(id, l);
      this.sales.length = sales;
      this.nextId = nextId;
    };
  }

  async list(filter: MarketFilter): Promise<Page<MarketListing>> {
    let items = [...this.listings.values()].sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime() || b.id - a.id);
    if (filter.itemId) items = items.filter((l) => l.item.id === filter.itemId);
    if (filter.search) items = items.filter((l) => l.item.name.toLowerCase().includes(filter.search!.toLowerCase()));
    if (filter.since) items = items.filter((l) => l.createdAt >= filter.since!);
    const start = (filter.page - 1) * filter.pageSize;
    return { items: items.slice(start, start + filter.pageSize), page: filter.page, pageSize: filter.pageSize, total: items.length };
  }

  async find(listingId: number) {
    return this.listings.get(listingId) ?? null;
  }

  async bySeller(sellerId: number) {
    return [...this.listings.values()].filter((l) => l.sellerId === sellerId).sort((a, b) => b.id - a.id);
  }

  async create(l: NewListing) {
    let itemId = this.itemIds.get(l.itemKey);
    if (!itemId) {
      itemId = this.itemIds.size + 1;
      this.itemIds.set(l.itemKey, itemId);
    }
    const listing: MarketListing = {
      id: this.nextId++,
      item: { id: itemId, name: l.itemKey, type: "", image: null },
      itemKey: l.itemKey,
      quantity: l.quantity,
      price: l.price,
      currency: l.currency,
      stackable: l.stackable,
      sellerId: l.sellerId,
      sellerName: await this.names(l.sellerId),
      createdAt: new Date(this.clock()),
      bonus: { attack: 0, defense: 0, magic: 0, slots: 0 },
    };
    this.listings.set(listing.id, listing);
    return listing;
  }

  private remove(l: MarketListing): TakenListing {
    this.listings.delete(l.id);
    return { id: l.id, itemId: l.item.id, itemKey: l.itemKey!, quantity: l.quantity, price: l.price, currency: l.currency, sellerId: l.sellerId };
  }

  async take(listingId: number) {
    const l = this.listings.get(listingId);
    return l ? this.remove(l) : null;
  }

  async takeBack(listingId: number, sellerId: number) {
    const l = this.listings.get(listingId);
    return l && l.sellerId === sellerId ? this.remove(l) : null;
  }

  async logSale(sale: MarketSale) {
    this.sales.push(sale);
  }

  /** Test helper: moves an offer back in time. */
  age(listingId: number, ms: number) {
    const l = this.listings.get(listingId);
    if (l) l.createdAt = new Date(l.createdAt.getTime() - ms);
  }
}
