import type { Queryable } from "../../database/pool.js";
import { offsetOf, type Page } from "../../shared/http/pagination.js";
import type { Item, ItemFilter, ItemRepository } from "./item.repository.js";
import { containing } from "../../shared/text.js";

export const ITEM_COLUMNS = `
  i.id, i.name, i.item_type, i.friendly_type_name, i.description, i.image, i.level_to_use,
  i.price_to_sell, i.price_to_buy, i.equipment_attack, i.equipment_defense, i.equipment_magic,
  i.equipment_slots, i.equipment_vocation, i.equipment_weapon_onehand, i.stackable, i.peso_em_oz, i.tier_class`;

export interface ItemRow {
  id: number;
  name: string;
  item_type: string;
  friendly_type_name: string;
  description: string | null;
  image: string | null;
  level_to_use: number;
  price_to_sell: number;
  price_to_buy: number;
  equipment_attack: number | null;
  equipment_defense: number | null;
  equipment_magic: number | null;
  equipment_slots: number | null;
  equipment_vocation: string | null;
  equipment_weapon_onehand: boolean;
  stackable: boolean;
  peso_em_oz: number | null;
  tier_class: number | null;
}

export function toItem(r: ItemRow): Item {
  return {
    id: r.id,
    name: r.name,
    type: r.item_type,
    typeName: r.friendly_type_name,
    image: r.image,
    description: r.description,
    levelToUse: r.level_to_use,
    priceToSell: r.price_to_sell,
    priceToBuy: r.price_to_buy,
    attack: r.equipment_attack,
    defense: r.equipment_defense,
    magic: r.equipment_magic,
    slots: r.equipment_slots,
    vocation: r.equipment_vocation,
    oneHanded: r.equipment_weapon_onehand,
    stackable: r.stackable,
    weight: r.peso_em_oz,
    tier: r.tier_class,
  };
}

export class PgItemRepository implements ItemRepository {
  constructor(private readonly db: Queryable) {}

  async list(filter: ItemFilter): Promise<Page<Item>> {
    const where = ["i.status = true"];
    const params: unknown[] = [];
    if (filter.type) {
      params.push(filter.type);
      where.push(`i.item_type = $${params.length}`);
    }
    if (filter.search) {
      params.push(containing(filter.search));
      where.push(`i.name ilike $${params.length}`);
    }
    if (filter.vocation) {
      params.push(containing(filter.vocation));
      where.push(`(i.equipment_vocation is null or i.equipment_vocation = '' or i.equipment_vocation ilike $${params.length})`);
    }
    const clause = where.join(" and ");
    const total = await this.db.query<{ n: number }>(`select count(*)::int as n from home_item i where ${clause}`, params);
    params.push(filter.pageSize, offsetOf(filter));
    const { rows } = await this.db.query<ItemRow>(
      `select ${ITEM_COLUMNS} from home_item i where ${clause}
        order by i.level_to_use, i.name limit $${params.length - 1} offset $${params.length}`,
      params,
    );
    return { items: rows.map(toItem), page: filter.page, pageSize: filter.pageSize, total: total.rows[0]!.n };
  }

  async findById(id: number): Promise<Item | null> {
    const { rows } = await this.db.query<ItemRow>(`select ${ITEM_COLUMNS} from home_item i where i.id = $1`, [id]);
    return rows[0] ? toItem(rows[0]) : null;
  }

  async listTypes(): Promise<{ type: string; typeName: string; count: number }[]> {
    const { rows } = await this.db.query<{ item_type: string; friendly_type_name: string; n: number }>(
      `select item_type, min(friendly_type_name) as friendly_type_name, count(*)::int as n
         from home_item where status = true group by item_type order by item_type`,
    );
    return rows.map((r) => ({ type: r.item_type, typeName: r.friendly_type_name, count: r.n }));
  }
}
