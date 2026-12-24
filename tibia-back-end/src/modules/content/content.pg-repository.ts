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
  dropa_de?: string | null;
  imbuing_slots?: number | null;
  protecao?: string | null;
  protecao_elementos?: string | null;
  equipment_movement_speed_to_travel?: number | null;
  dust?: number | null;
}

/** "5 % -3 %" with "fire,ice" is { fire: 5, ice: -3 }: the numbers and the elements come in the same order. */
function protectionOf(numbers: string, elements: string): Record<string, number> {
  const shares = numbers.match(/-?\d+/g) ?? [];
  return Object.fromEntries(elements.split(",").slice(0, shares.length).map((element, i) => [element.trim(), Number(shares[i])]));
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
  const drops = (r.dropa_de ?? "").split(",").map((s) => s.trim()).filter((s) => /^[a-z0-9_]+$/.test(s));
  if (r.item_type === "material" && drops.length > 0) item.drops_in = drops;
  if (r.imbuing_slots != null && r.imbuing_slots > 0) item.imbuement_slots = Number(r.imbuing_slots);
  if (r.protecao != null && r.protecao.trim() !== "") {
    item.protection = r.protecao;
    if (r.protecao_elementos != null) item.protects = protectionOf(r.protecao, r.protecao_elementos);
  }
  if (r.equipment_movement_speed_to_travel != null && r.equipment_movement_speed_to_travel > 0) item.speed = Number(r.equipment_movement_speed_to_travel);
  if (r.dust != null) item.dust = Number(r.dust);
  return item;
}

interface VocationRow {
  /** home_vocation.name: the game's key (knight, paladin...). */
  game_key: string;
  /** home_vocation.description: the title the site shows ("Knight"). */
  title: string;
  selection_text: string | null;
  start_health: number;
  start_mana: number;
  mana_regeneration: number;
  movement_speed: number;
  defense: number;
}

/** Turns a home_vocation row into the vocation the game reads (the spell list is added later). */
export function toContentVocation(r: VocationRow): Omit<ContentVocation, "spells"> {
  return {
    name: r.title,
    description: r.selection_text ?? "",
    max_health: Number(r.start_health),
    max_mana: Number(r.start_mana),
    mana_regeneration: Number(r.mana_regeneration),
    movement_speed: Number(r.movement_speed),
    defense: Number(r.defense),
  };
}

/** What home_spells.effect_data holds: the rest of SpellData, under its own names. */
export interface SpellEffectData {
  order: number;
  duration: number;
  area_radius: number;
  projectile_speed: number;
  damage_buff_multiplier: number;
  defense_buff: number;
  speed_buff_multiplier: number;
  taunt_targets: boolean;
  support_target_group: string;
  unlocked_by_default: boolean;
  orbit: boolean;
  icon: string;
}

interface SpellRow {
  game_key: string;
  name: string;
  spell_words: string;
  vocation_key: string;
  mana: number;
  level: number;
  /** heal_min of the site; the game's spells heal a fixed amount (heal_min = heal_max). */
  heal_min: number;
  /** "group" of the site: the cast type (target, area...). */
  cast_type: string;
  /** effect of the site: the element (fire, holy...). */
  element: string;
  cooldown: number;
  damage: number;
  effect_data: SpellEffectData;
}

/** Turns a home_spells row into the spell the game reads, with the names of SpellData. */
export function toContentSpell(r: SpellRow): ContentSpell {
  const e = r.effect_data;
  return {
    spell_name: r.spell_words,
    display_name: r.name,
    vocation: r.vocation_key,
    mana_cost: Number(r.mana),
    cooldown: Number(r.cooldown),
    damage: Number(r.damage),
    heal_amount: Number(r.heal_min),
    level_required: Number(r.level),
    cast_type: r.cast_type,
    element: r.element,
    duration: Number(e.duration),
    area_radius: Number(e.area_radius),
    projectile_speed: Number(e.projectile_speed),
    damage_buff_multiplier: Number(e.damage_buff_multiplier),
    defense_buff: Number(e.defense_buff),
    speed_buff_multiplier: Number(e.speed_buff_multiplier),
    taunt_targets: Boolean(e.taunt_targets),
    support_target_group: String(e.support_target_group),
    unlocked_by_default: Boolean(e.unlocked_by_default),
    orbit: Boolean(e.orbit),
    icon: String(e.icon),
  };
}

interface TalentRow {
  game_key: string;
  title: string;
  description: string;
  col: number;
  row: number;
  parent_key: string | null;
  level: number;
  cost: number;
  branch: string;
  bonus: Record<string, number>;
}

/** Turns a home_talent_node row into the node the game reads. */
export function toContentTalent(r: TalentRow): ContentTalentNode {
  return {
    id: r.game_key,
    title: r.title,
    desc: r.description,
    col: Number(r.col),
    row: Number(r.row),
    parent: r.parent_key ?? "",
    level: Number(r.level),
    cost: Number(r.cost),
    branch: r.branch,
    bonus: r.bonus,
  };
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
      `select s.game_key, s.name, s.spell_words, lower(v.name) as vocation_key, s.mana, s.level,
              s.heal_min, s."group" as cast_type, s.effect as element, s.cooldown, s.damage, s.effect_data
         from home_spells s
         join home_vocation v on lower(v.name) = lower(s.vocation) and v.start_health is not null
        where s.game_key is not null and s.status = true
        order by (s.effect_data->>'order')::int nulls last, s.id`,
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
