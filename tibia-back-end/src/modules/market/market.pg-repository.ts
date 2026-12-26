import { PIECE_COLUMNS, pieceQuality, pieceValues, qualityColumns, type QualityRow } from "../../shared/item-bonus.js";
import type { Queryable } from "../../database/pool.js";
import { offsetOf, type Page } from "../../shared/http/pagination.js";
import { containing } from "../../shared/text.js";
import type { MarketCurrency, MarketFilter, MarketListing, MarketRepository, MarketSale, NewListing, TakenListing } from "./market.repository.js";

interface ListingRow extends QualityRow {
  id: number; quantity: number; price: number; currency: MarketCurrency; stackable: boolean; created_at: Date;
  item_id: number; item_name: string; item_type: string; image: string | null; game_key: string | null;
  seller_id: number; seller_name: string;
}

const COLUMNS = `m.id, m.quantity::int as quantity, m.price::int as price, m.currency, m.stackable, m.created_at, m.item_id::int as item_id,
  i.name as item_name, i.item_type, i.image, i.game_key, m.seller_id::int as seller_id, p.name as seller_name,
  ${qualityColumns("m")}`;
/** The item that stands for gems on sale: offers of the gem exchange, which the market leaves alone. */
export const GEM_ITEM = "(select id from home_item where game_key = 'gem')";
const NOT_GEMS = `item_id is distinct from ${GEM_ITEM}`;
const FROM = `from home_marketitem m join home_item i on i.id = m.item_id join home_player p on p.id = m.seller_id`;

const toListing = (r: ListingRow): MarketListing => ({
  id: Number(r.id),
  item: { id: r.item_id, name: r.item_name, type: r.item_type, image: r.image },
  itemKey: r.game_key,
  quantity: r.quantity,
  price: r.price,
  currency: r.currency,
  stackable: r.stackable,
  sellerId: r.seller_id,
  sellerName: r.seller_name,
  createdAt: r.created_at,
  quality: pieceQuality(r),
});

/** The columns that go back to the game when an offer leaves the market. */
const TAKEN = `returning id, item_id::int as item_id, quantity::int as quantity, price::int as price, currency, seller_id::int as seller_id,
  ${qualityColumns("home_marketitem")},
  (select game_key from home_item where id = home_marketitem.item_id) as game_key`;
interface TakenRow extends QualityRow { id: number; item_id: number; quantity: number; price: number; currency: MarketCurrency; seller_id: number; game_key: string }
const toTaken = (r: TakenRow): TakenListing => ({
  id: Number(r.id), itemId: r.item_id, itemKey: r.game_key, quantity: r.quantity, price: r.price, currency: r.currency, sellerId: r.seller_id, quality: pieceQuality(r),
});

export class PgMarketRepository implements MarketRepository {
  constructor(private readonly db: Queryable) {}

  async list(filter: MarketFilter): Promise<Page<MarketListing>> {
    const where = [`m.${NOT_GEMS}`];
    const params: unknown[] = [];
    if (filter.itemId) {
      params.push(filter.itemId);
      where.push(`m.item_id = $${params.length}`);
    }
    if (filter.search) {
      params.push(containing(filter.search));
      where.push(`i.name ilike $${params.length}`);
    }
    if (filter.itemKeys) {
      params.push(filter.itemKeys);
      where.push(`i.game_key = any($${params.length})`);
    }
    if (filter.since) {
      params.push(filter.since);
      where.push(`m.created_at >= $${params.length}`);
    }
    const clause = `where ${where.join(" and ")}`;
    // The seller is not needed to count, and the item only when something of it is searched.
    const counted = filter.search || filter.itemKeys ? "from home_marketitem m join home_item i on i.id = m.item_id" : "from home_marketitem m";
    const total = await this.db.query<{ n: number }>(`select count(*)::int as n ${counted} ${clause}`, params);
    params.push(filter.pageSize, offsetOf(filter));
    const { rows } = await this.db.query<ListingRow>(
      `select ${COLUMNS} ${FROM} ${clause} order by m.created_at desc, m.id desc limit $${params.length - 1} offset $${params.length}`,
      params,
    );
    return { items: rows.map(toListing), page: filter.page, pageSize: filter.pageSize, total: total.rows[0]!.n };
  }

  async find(listingId: number) {
    const { rows } = await this.db.query<ListingRow>(`select ${COLUMNS} ${FROM} where m.id = $1 and m.${NOT_GEMS}`, [listingId]);
    return rows[0] ? toListing(rows[0]) : null;
  }

  async bySeller(sellerId: number) {
    const { rows } = await this.db.query<ListingRow>(
      `select ${COLUMNS} ${FROM} where m.seller_id = $1 and m.${NOT_GEMS} order by m.created_at desc`,
      [sellerId],
    );
    return rows.map(toListing);
  }

  async create(l: NewListing) {
    const { rows } = await this.db.query<{ id: number }>(
      `insert into home_marketitem (quantity, price, stackable, created_at, item_id, seller_id, currency, ${PIECE_COLUMNS})
       select $1, $2, $3, now(), i.id, $4, $6, ${pieceValues("$7", "$8", "$9")}
         from home_item i where i.game_key = $5
       returning id`,
      [l.quantity, l.price, l.stackable, l.sellerId, l.itemKey, l.currency, l.quality?.rarity ?? null, l.quality?.attack ?? 0, l.quality?.defense ?? 0],
    );
    return rows[0] ? this.find(Number(rows[0].id)) : null;
  }

  async take(listingId: number) {
    const { rows } = await this.db.query<TakenRow>(`delete from home_marketitem where id = $1 and ${NOT_GEMS} ${TAKEN}`, [listingId]);
    return rows[0] ? toTaken(rows[0]) : null;
  }

  async takeBack(listingId: number, sellerId: number) {
    const { rows } = await this.db.query<TakenRow>(
      `delete from home_marketitem where id = $1 and seller_id = $2 and ${NOT_GEMS} ${TAKEN}`,
      [listingId, sellerId],
    );
    return rows[0] ? toTaken(rows[0]) : null;
  }

  async logSale(s: MarketSale) {
    await this.db.query(
      `insert into home_markettransactionlog (quantity, price, date, item_id, buyer_id, seller_id, currency) values ($1, $2, now(), $3, $4, $5, $6)`,
      [s.quantity, s.price, s.itemId, s.buyerId, s.sellerId, s.currency],
    );
  }
}
