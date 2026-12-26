import type { Db } from "../../database/pool.js";
import { PIECE_COLUMNS, pieceValues } from "../../shared/item-bonus.js";
import { GEM_ITEM } from "../market/market.pg-repository.js";
import type { GemOffer, GemOfferRepository } from "./gem-offer.repository.js";

const COLUMNS = `o.id::int as id, o.seller_id::int as "sellerId", p.name as "sellerName", o.quantity::int as gems, o.price::int as gold`;
const OFFERS = `from home_marketitem o join home_player p on p.id = o.seller_id where o.item_id = ${GEM_ITEM}`;

export class PgGemOfferRepository implements GemOfferRepository {
  constructor(private readonly db: Db) {}

  async list(limit: number) {
    const { rows } = await this.db.query<GemOffer>(
      `select ${COLUMNS} ${OFFERS} order by o.price::float8 / o.quantity, o.id limit $1`, [limit]);
    return rows;
  }

  async bySeller(sellerId: number) {
    const { rows } = await this.db.query<GemOffer>(`select ${COLUMNS} ${OFFERS} and o.seller_id = $1 order by o.id desc`, [sellerId]);
    return rows;
  }

  async create(sellerId: number, gems: number, gold: number) {
    const { rows } = await this.db.query<{ id: number }>(
      `insert into home_marketitem (item_id, seller_id, quantity, price, currency, stackable, created_at, ${PIECE_COLUMNS})
       values (${GEM_ITEM}, $1, $2, $3, 'gold', true, now(), ${pieceValues("null", "0", "0")}) returning id::int as id`,
      [sellerId, gems, gold]);
    return rows[0]!.id;
  }

  async take(offerId: number) {
    const { rows } = await this.db.query<GemOffer>(
      `delete from home_marketitem o using home_player p
        where p.id = o.seller_id and o.item_id = ${GEM_ITEM} and o.id = $1 returning ${COLUMNS}`, [offerId]);
    return rows[0] ?? null;
  }

  async logSale({ gems, gold, sellerId }: GemOffer, buyerId: number) {
    await this.db.query(
      `insert into home_markettransactionlog (item_id, quantity, price, currency, date, buyer_id, seller_id)
       values (${GEM_ITEM}, $1, $2, 'gold', now(), $3, $4)`, [gems, gold, buyerId, sellerId]);
  }
}
