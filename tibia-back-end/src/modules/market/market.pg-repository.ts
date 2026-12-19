import type { Queryable } from "../../database/pool.js";
import type { Transaction } from "../../database/unit-of-work.js";
import { offsetOf, type Page } from "../../shared/http/pagination.js";
import type { MarketCurrency, MarketFilter, MarketListing, MarketRepository, MarketSale, NewListing, TakenListing } from "./market.repository.js";

interface ListingRow {
  id: number; quantity: number; price: number; currency: MarketCurrency; stackable: boolean; created_at: Date;
  item_id: number; item_name: string; item_type: string; image: string | null; game_key: string | null;
  seller_id: number; seller_name: string;
  bonus_equipment_attack: number; bonus_equipment_defense: number; bonus_equipment_magic: number; bonus_equipment_slots: number;
}

const COLUMNS = `m.id, m.quantity::int as quantity, m.price::int as price, m.currency, m.stackable, m.created_at, m.item_id::int as item_id,
  i.name as item_name, i.item_type, i.image, i.game_key, m.seller_id::int as seller_id, p.name as seller_name,
  m.bonus_equipment_attack, m.bonus_equipment_defense, m.bonus_equipment_magic, m.bonus_equipment_slots`;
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
  bonus: {
    attack: r.bonus_equipment_attack, defense: r.bonus_equipment_defense,
    magic: r.bonus_equipment_magic, slots: r.bonus_equipment_slots,
  },
});

/** The columns that go back to the game when an offer leaves the market. */
const TAKEN = `returning id, item_id::int as item_id, quantity::int as quantity, price::int as price, currency, seller_id::int as seller_id,
  (select game_key from home_item where id = home_marketitem.item_id) as game_key`;
interface TakenRow { id: number; item_id: number; quantity: number; price: number; currency: MarketCurrency; seller_id: number; game_key: string }
const toTaken = (r: TakenRow): TakenListing => ({
  id: Number(r.id), itemId: r.item_id, itemKey: r.game_key, quantity: r.quantity, price: r.price, currency: r.currency, sellerId: r.seller_id,
});

export class PgMarketRepository implements MarketRepository {
  constructor(private readonly db: Queryable) {}

  async list(filter: MarketFilter): Promise<Page<MarketListing>> {
    const where: string[] = [];
    const params: unknown[] = [];
    if (filter.itemId) {
      params.push(filter.itemId);
      where.push(`m.item_id = $${params.length}`);
    }
    if (filter.search) {
      params.push(`%${filter.search}%`);
      where.push(`i.name ilike $${params.length}`);
    }
    if (filter.since) {
      params.push(filter.since);
      where.push(`m.created_at >= $${params.length}`);
    }
    const clause = where.length ? `where ${where.join(" and ")}` : "";
    const total = await this.db.query<{ n: number }>(`select count(*)::int as n ${FROM} ${clause}`, params);
    params.push(filter.pageSize, offsetOf(filter));
    const { rows } = await this.db.query<ListingRow>(
      `select ${COLUMNS} ${FROM} ${clause} order by m.created_at desc limit $${params.length - 1} offset $${params.length}`,
      params,
    );
    return { items: rows.map(toListing), page: filter.page, pageSize: filter.pageSize, total: total.rows[0]!.n };
  }

  /** The caller's transaction when there is one, so its steps see each other. */
  private q(tx?: Transaction): Queryable {
    return tx ?? this.db;
  }

  async find(listingId: number, tx?: Transaction) {
    const { rows } = await this.q(tx).query<ListingRow>(`select ${COLUMNS} ${FROM} where m.id = $1`, [listingId]);
    return rows[0] ? toListing(rows[0]) : null;
  }

  async bySeller(sellerId: number, tx?: Transaction) {
    const { rows } = await this.q(tx).query<ListingRow>(
      `select ${COLUMNS} ${FROM} where m.seller_id = $1 order by m.created_at desc`,
      [sellerId],
    );
    return rows.map(toListing);
  }

  async create(l: NewListing, tx?: Transaction) {
    // An offer from the game never carries rolled bonuses, so they are all 0.
    const { rows } = await this.q(tx).query<{ id: number }>(
      `insert into home_marketitem (quantity, price, stackable, created_at, item_id, seller_id,
         bonus_equipment_attack, bonus_equipment_defense, bonus_equipment_magic, bonus_equipment_slots,
         bonus_food_heal_amount, bonus_food_mana_amount, bonus_potion_attack_amount, bonus_potion_defense_amount,
         bonus_potion_effect_duration, bonus_potion_heal_amount, bonus_potion_mana_amount,
         bonus_equipment_movement_speed_to_travel, bonus_potion_magic_amount, bonus_potion_movement_speed_to_travel_amount, currency)
       select $1, $2, $3, now(), i.id, $4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, $6
         from home_item i where i.game_key = $5
       returning id`,
      [l.quantity, l.price, l.stackable, l.sellerId, l.itemKey, l.currency],
    );
    return rows[0] ? this.find(Number(rows[0].id), tx) : null;
  }

  async take(listingId: number, tx?: Transaction) {
    const { rows } = await this.q(tx).query<TakenRow>(`delete from home_marketitem where id = $1 ${TAKEN}`, [listingId]);
    return rows[0] ? toTaken(rows[0]) : null;
  }

  async takeBack(listingId: number, sellerId: number, tx?: Transaction) {
    const { rows } = await this.q(tx).query<TakenRow>(
      `delete from home_marketitem where id = $1 and seller_id = $2 ${TAKEN}`,
      [listingId, sellerId],
    );
    return rows[0] ? toTaken(rows[0]) : null;
  }

  async logSale(s: MarketSale, tx?: Transaction) {
    await this.q(tx).query(
      `insert into home_markettransactionlog (quantity, price, date, item_id, buyer_id, seller_id, currency) values ($1, $2, now(), $3, $4, $5, $6)`,
      [s.quantity, s.price, s.itemId, s.buyerId, s.sellerId, s.currency],
    );
  }
}
