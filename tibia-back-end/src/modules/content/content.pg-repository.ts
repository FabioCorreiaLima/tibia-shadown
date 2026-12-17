import type { Queryable } from "../../database/pool.js";
import type { ContentItem, ContentMerchant, ContentRepository } from "./content.repository.js";

interface ItemRow {
  game_key: string;
  name: string;
  item_type: string;
  equipment_slot: string | null;
  rarity: string | null;
  level_to_use: number;
  equipment_vocation: string | null;
  price_to_buy: number;
  price_to_sell: number;
  description: string | null;
  equipment_attack: number | null;
  equipment_defense: number | null;
  equipment_armor: number | null;
  dano_medio: string | null;
  dano_elemental: string | null;
  alcance: string | null;
  equipment_weapon_onehand: boolean;
  bonus: string | null;
  efeito: string | null;
  max_stack: number | null;
  max_durability: number | null;
}

/** Turns a home_item row into the item the game reads. Empty fields are left out. */
export function toContentItem(r: ItemRow): ContentItem {
  const item: ContentItem = {
    name: r.name,
    type: r.item_type,
    slot: r.equipment_slot ?? "",
    rarity: r.rarity ?? "common",
    level: r.level_to_use,
    vocations: r.equipment_vocation ? r.equipment_vocation.split(",").map((v) => v.trim()).filter(Boolean) : [],
    price: r.price_to_buy,
    sell: r.price_to_sell,
    desc: r.description ?? "",
  };
  if (r.equipment_attack !== null) item.attack = r.equipment_attack;
  if (r.equipment_defense !== null) item.defense = r.equipment_defense;
  if (r.equipment_armor !== null) item.armor = r.equipment_armor;
  if (r.dano_medio !== null) item.damage = r.dano_medio;
  if (r.dano_elemental !== null) item.element = r.dano_elemental;
  if (r.alcance !== null && r.alcance.trim() !== "" && !Number.isNaN(Number(r.alcance))) item.range = Number(r.alcance);
  if (!r.equipment_weapon_onehand) item.hands = 2;
  if (r.bonus !== null) item.bonus = r.bonus;
  if (r.efeito !== null) item.effect = r.efeito;
  if (r.max_stack !== null) item.stack = r.max_stack;
  if (r.max_durability !== null) item.durability = r.max_durability;
  return item;
}

export class PgContentRepository implements ContentRepository {
  constructor(private readonly db: Queryable) {}

  async version(): Promise<number> {
    const { rows } = await this.db.query<{ version: number }>("select version from home_content_version where id = 1");
    return rows[0]?.version ?? 0;
  }

  async items(): Promise<Array<[string, ContentItem]>> {
    const { rows } = await this.db.query<ItemRow>(
      `select game_key, name, item_type, equipment_slot, rarity, level_to_use, equipment_vocation,
              price_to_buy, price_to_sell, description, equipment_attack, equipment_defense,
              equipment_armor, dano_medio, dano_elemental, alcance, equipment_weapon_onehand,
              bonus, efeito, max_stack, max_durability
         from home_item
        where game_key is not null and status = true
        order by game_order nulls last, id`,
    );
    return rows.map((r) => [r.game_key, toContentItem(r)]);
  }

  async merchants(): Promise<Array<[string, ContentMerchant]>> {
    const { rows } = await this.db.query<{ game_key: string; name: string; itens: unknown }>(
      `select n.game_key, n.name, s.itens
         from home_npc n
         left join lateral (
           select itens from home_npcitemssells where npc_id = n.id order by id limit 1
         ) s on true
        where n.game_key is not null and n.status = true
        order by n.id`,
    );
    return rows.map((r) => [
      r.game_key,
      { name: r.name, items: Array.isArray(r.itens) ? r.itens.map((key) => String(key)) : [] },
    ]);
  }
}
