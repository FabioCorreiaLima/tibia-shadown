import type { Db } from "../../database/pool.js";
import type { GemOffer, GemOfferRepository } from "./gem-offer.repository.js";

const COLUMNS = `o.id::int as id, o.seller_id::int as "sellerId", p.name as "sellerName", o.gems, o.gold`;
const FROM = "home_player p on p.id = o.seller_id";

export class PgGemOfferRepository implements GemOfferRepository {
  constructor(private readonly db: Db) {}

  async list(limit: number) {
    const { rows } = await this.db.query<GemOffer>(
      `select ${COLUMNS} from home_gem_offer o join ${FROM} order by o.gold::float8 / o.gems, o.id limit $1`, [limit]);
    return rows;
  }

  async bySeller(sellerId: number) {
    const { rows } = await this.db.query<GemOffer>(
      `select ${COLUMNS} from home_gem_offer o join ${FROM} where o.seller_id = $1 order by o.id desc`, [sellerId]);
    return rows;
  }

  async create(sellerId: number, gems: number, gold: number) {
    const { rows } = await this.db.query<{ id: number }>(
      "insert into home_gem_offer (seller_id, gems, gold) values ($1, $2, $3) returning id::int as id", [sellerId, gems, gold]);
    return rows[0]!.id;
  }

  async take(offerId: number) {
    const { rows } = await this.db.query<GemOffer>(
      `delete from home_gem_offer o using home_player p where p.id = o.seller_id and o.id = $1 returning ${COLUMNS}`, [offerId]);
    return rows[0] ?? null;
  }
}
