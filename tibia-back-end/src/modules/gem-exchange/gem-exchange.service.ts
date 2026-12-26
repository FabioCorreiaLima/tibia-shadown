import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { GemService } from "../gems/gem.service.js";
import type { GoldService } from "../gold/gold.service.js";
import { MARKET_RULES, marketFee } from "../market/market.service.js";
import type { PlayerService } from "../players/player.service.js";
import { assertUnlocked } from "../players/unlock-rules.js";
import type { GemOffer, GemOfferRepository } from "./gem-offer.repository.js";

/** The numbers of the exchange. Prices are for the whole offer, in gold. */
export const EXCHANGE_RULES = {
  maxOffers: 5,
  minGems: 5,
  maxGems: 5_000,
  minGold: MARKET_RULES.minPrice,
  maxGold: MARKET_RULES.maxPrice,
  /** Share of the gold the exchange keeps from the seller, as in the market. */
  feePercent: MARKET_RULES.feePercent,
  /** Offers shown, the cheapest gems first. */
  shown: 50,
} as const;

const GONE = { message: "This offer is no longer on sale", code: "LISTING_GONE" };

/** Players trade gems for gold: who bought gems gets gold, and who only plays gets gems. */
export class GemExchangeService {
  constructor(
    private readonly offers: GemOfferRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    private readonly gold: GoldService,
    /** Each offer, purchase and cancel is one transaction. */
    private readonly uow: UnitOfWork,
  ) {}

  /** The offers of the others, the character's own and the rules. */
  async view(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const [all, mine] = await Promise.all([this.offers.list(EXCHANGE_RULES.shown), this.offers.bySeller(playerId)]);
    return { rules: EXCHANGE_RULES, offers: all.filter((o) => o.sellerId !== playerId), mine };
  }

  /** Puts gems on sale; they leave the seller's wallet while the offer stands. */
  async sell(accountId: number, playerId: number, gems: number, gold: number) {
    return this.uow.run(async () => {
      // Locked, so two offers at once are counted one after the other.
      assertUnlocked(await this.players.lockOwned(accountId, playerId), "market");
      if ((await this.offers.bySeller(playerId)).length >= EXCHANGE_RULES.maxOffers) {
        throw new AppError(`At most ${EXCHANGE_RULES.maxOffers} offers at a time`, 422, "TOO_MANY_LISTINGS");
      }
      const id = await this.offers.create(playerId, gems, gold);
      return { id, gems: await this.gems.spend(playerId, gems, "exchange_offer", String(id), "This offer", GONE) };
    });
  }

  /** Buys a whole offer: gold to the seller, minus the fee, and gems to the buyer. */
  async buy(accountId: number, playerId: number, offerId: number) {
    assertUnlocked(await this.players.getOwned(accountId, playerId), "market");
    return this.uow.run(async () => {
      const offer = await this.taken(offerId);
      if (offer.sellerId === playerId) throw new AppError("This offer is yours", 422, "OWN_LISTING");
      // In the order of the ids, so two players buying from each other at once never wait on each other.
      for (const id of [playerId, offer.sellerId].sort((a, b) => a - b)) await this.players.lock(id);
      const ref = String(offerId);
      const gold = await this.gold.spend(playerId, offer.gold, "exchange_buy", ref, "This offer");
      await this.gold.grant(offer.sellerId, offer.gold - marketFee(offer.gold), "exchange_sale", ref);
      const { balance: gems } = await this.gems.reward(playerId, offer.gems, "exchange_buy", ref);
      await this.offers.logSale(offer, playerId);
      return { bought: offer.gems, spent: offer.gold, gold, gems };
    });
  }

  /** Takes the seller's own offer back; the gems return to the wallet. */
  async cancel(accountId: number, playerId: number, offerId: number) {
    await this.players.getOwned(accountId, playerId);
    return this.uow.run(async () => {
      const offer = await this.taken(offerId);
      if (offer.sellerId !== playerId) throw new AppError(GONE.message, 404, GONE.code);
      return { gems: (await this.gems.reward(playerId, offer.gems, "exchange_back", String(offerId))).balance };
    });
  }

  /** Takes the offer out of the list; a failure later in the same transaction puts it back. */
  private async taken(offerId: number): Promise<GemOffer> {
    const offer = await this.offers.take(offerId);
    if (!offer) throw new AppError(GONE.message, 404, GONE.code);
    return offer;
  }
}
