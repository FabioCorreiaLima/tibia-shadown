import type { Queryable } from "../../database/pool.js";
import type {
  ContentItem,
  ContentMerchant,
  ContentRepository,
  ContentSpell,
  ContentTalentNode,
  ContentTalentTree,
  ContentVocation,
} from "./content.repository.js";
import { EVERY_VOCATION } from "./content.repository.js";
import {
  toContentItem, toContentSpell, toContentTalent, toContentVocation,
  type ItemRow, type SpellRow, type TalentRow, type VocationRow,
} from "./content-rows.js";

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
              bonus, efeito, max_stack, max_durability, dropa_de, imbuing_slots, protecao, protecao_elementos,
              equipment_movement_speed_to_travel, dust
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

  async vocations(): Promise<Array<[string, Omit<ContentVocation, "spells">]>> {
    const { rows } = await this.db.query<VocationRow>(
      `select lower(name) as game_key, description as title, selection_text, start_health, start_mana,
              mana_regeneration, movement_speed, defense
         from home_vocation
        where start_health is not null
        order by id`,
    );
    return rows.map((r) => [r.game_key, toContentVocation(r)]);
  }

  async spells(): Promise<Array<[string, ContentSpell]>> {
    const { rows } = await this.db.query<SpellRow>(
      `select s.game_key, coalesce(s.effect_data->>'title', s.name) as name, s.spell_words, coalesce(lower(v.name), $1) as vocation_key, s.mana, s.level,
              s.heal_min, s."group" as cast_type, s.effect as element, s.cooldown, s.damage, s.effect_data
         from home_spells s
         left join home_vocation v on lower(v.name) = lower(s.vocation) and v.start_health is not null
        where s.game_key is not null and s.status = true and (v.id is not null or lower(s.vocation) = $1)
        order by (s.effect_data->>'order')::int nulls last, s.id`,
      [EVERY_VOCATION],
    );
    return rows.map((r) => [r.game_key, toContentSpell(r)]);
  }

  async talentTree(): Promise<ContentTalentTree | null> {
    const { rows } = await this.db.query<ContentTalentTree>(
      `select columns, rows, points_per_levels from home_talent_tree where game_key = 'main'`,
    );
    const tree = rows[0];
    return tree
      ? { columns: Number(tree.columns), rows: Number(tree.rows), points_per_levels: Number(tree.points_per_levels) }
      : null;
  }

  async talents(): Promise<ContentTalentNode[]> {
    const { rows } = await this.db.query<TalentRow>(
      `select game_key, title, description, col, row, parent_key, level, cost, branch, bonus
         from home_talent_node
        where tree_key = 'main'
        order by game_order`,
    );
    return rows.map(toContentTalent);
  }
}
