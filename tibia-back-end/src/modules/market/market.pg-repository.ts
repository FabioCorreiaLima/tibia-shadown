import type { Queryable } from "../../database/pool.js";
import { offsetOf, type Page } from "../../shared/http/pagination.js";
import type { MarketFilter, MarketListing, MarketRepository } from "./market.repository.js";

interface ListingRow {
  id: number; quantity: number; price: number; stackable: boolean; created_at: Date;
  item_id: number; item_name: string; item_type: string; image: string | null;
  seller_id: number; seller_name: string;
  bonus_equipment_attack: number; bonus_equipment_defense: number; bonus_equipment_magic: number; bonus_equipment_slots: number;
}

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
    const clause = where.length ? `where ${where.join(" and ")}` : "";
    const from = `from home_marketitem m join home_item i on i.id = m.item_id join home_player p on p.id = m.seller_id ${clause}`;
    const total = await this.db.query<{ n: number }>(`select count(*)::int as n ${from}`, params);
    params.push(filter.pageSize, offsetOf(filter));
    const { rows } = await this.db.query<ListingRow>(
      `select m.id, m.quantity, m.price, m.stackable, m.created_at, m.item_id, i.name as item_name, i.item_type, i.image,
              m.seller_id, p.name as seller_name, m.bonus_equipment_attack, m.bonus_equipment_defense,
              m.bonus_equipment_magic, m.bonus_equipment_slots
         ${from} order by m.created_at desc limit $${params.length - 1} offset $${params.length}`,
      params,
    );
    return {
      items: rows.map((r) => ({
        id: r.id,
        item: { id: r.item_id, name: r.item_name, type: r.item_type, image: r.image },
        quantity: r.quantity,
        price: r.price,
        stackable: r.stackable,
        sellerId: r.seller_id,
        sellerName: r.seller_name,
        createdAt: r.created_at,
        bonus: {
          attack: r.bonus_equipment_attack, defense: r.bonus_equipment_defense,
          magic: r.bonus_equipment_magic, slots: r.bonus_equipment_slots,
        },
      })),
      page: filter.page,
      pageSize: filter.pageSize,
      total: total.rows[0]!.n,
    };
  }
}
