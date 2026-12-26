import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { GemOffer, GemOfferRepository } from "./gem-offer.repository.js";

/** In-memory version for tests. */
export class InMemoryGemOfferRepository implements GemOfferRepository, Snapshottable {
  private readonly offers = new Map<number, GemOffer>();
  private lastId = 0;

  constructor(private readonly nameOf: (playerId: number) => string) {}

  snapshot() {
    return snapshotOf(this.offers);
  }

  async list(limit: number) {
    return [...this.offers.values()].sort((a, b) => a.gold / a.gems - b.gold / b.gems || a.id - b.id).slice(0, limit);
  }

  async bySeller(sellerId: number) {
    return [...this.offers.values()].filter((o) => o.sellerId === sellerId).reverse();
  }

  async create(sellerId: number, gems: number, gold: number) {
    const id = ++this.lastId;
    this.offers.set(id, { id, sellerId, sellerName: this.nameOf(sellerId), gems, gold });
    return id;
  }

  async take(offerId: number) {
    const offer = this.offers.get(offerId) ?? null;
    this.offers.delete(offerId);
    return offer;
  }

  async logSale() {}
}
