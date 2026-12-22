import type { Db, Queryable } from "../../database/pool.js";
import { PIECE_COLUMNS, pieceValues } from "../../shared/item-bonus.js";
import { BAG_SLOTS, cloneItems, EQUIPMENT_COLUMNS, type BagStack, type PlayerItems } from "./bag.js";
import type { Quality } from "./item-quality.js";
import type { PlayerItemsRepository } from "./player-items.repository.js";


/** One home_item row per game key, even if a key was ever written twice. */
const ITEM_BY_KEY = `(select distinct on (game_key) id, game_key from home_item where game_key is not null order by game_key, id)`;

interface Holders {
  playerId: number;
  inventoryId: number;
  equipmentId: number;
  slots: number;
}

/** The character's home_inventory and home_equipment rows, made if missing; locked when asked. */
async function holders(q: Queryable, playerId: number, lock: boolean): Promise<Holders> {
  const forUpdate = lock ? " for update" : "";
  let inv = (await q.query<{ id: number; slots: number }>(
    `select id, slots from home_inventory where player_id = $1${forUpdate}`, [playerId])).rows[0];
  if (!inv) {
    inv = (await q.query<{ id: number; slots: number }>(
      `insert into home_inventory (slots, player_id) values ($1, $2)
       on conflict (player_id) do update set slots = home_inventory.slots returning id, slots`, [BAG_SLOTS, playerId])).rows[0]!;
  }
  let eq = (await q.query<{ id: number }>(`select id from home_equipment where player_id = $1${forUpdate}`, [playerId])).rows[0];
  if (!eq) {
    eq = (await q.query<{ id: number }>(
      `insert into home_equipment (player_id) values ($1)
       on conflict (player_id) do update set player_id = excluded.player_id returning id`, [playerId])).rows[0]!;
  }
  return { playerId, inventoryId: inv.id, equipmentId: eq.id, slots: inv.slots };
}

interface QualityRow { rarity: Quality["rarity"] | null; attack: number; defense: number }
const QUALITY = "x.rarity, x.bonus_equipment_attack as attack, x.bonus_equipment_defense as defense";
const qualityOf = (r: QualityRow): Quality | undefined => (r.rarity ? { rarity: r.rarity, attack: r.attack, defense: r.defense } : undefined);

async function read(q: Queryable, h: Holders): Promise<PlayerItems> {
  const bag = await q.query<{ game_key: string; quantity: number; locked: boolean } & QualityRow>(
    `select i.game_key, x.quantity, ${QUALITY},
            exists (select 1 from home_favoriteinventoryitem f where f.inventory_slot_id = x.id) as locked
       from home_inventoryitem x join home_item i on i.id = x.item_id
      where x.inventory_id = $1 and i.game_key is not null order by x.inventory_slot, x.id`, [h.inventoryId]);
  const worn = await q.query<{ game_key: string; quantity: number; slot: string; locked: boolean } & QualityRow>(
    `select i.game_key, x.quantity, x.slot, ${QUALITY},
            exists (select 1 from home_favoriteequipmentitem f where f.equipment_slot_id = x.id) as locked
       from home_equipmentitem x join home_item i on i.id = x.item_id
      where x.equipment_id = $1 and i.game_key is not null order by x.id`, [h.equipmentId]);
  const items: PlayerItems = { slots: h.slots || BAG_SLOTS, bag: [], equipment: {}, ammo: 0, lockedSlots: [], wornQuality: {} };
  for (const r of bag.rows) {
    const quality = qualityOf(r);
    items.bag.push({ id: r.game_key, qty: Number(r.quantity), ...(r.locked && { locked: true }), ...(quality && { quality }) });
  }
  for (const r of worn.rows) {
    if (!(r.slot in EQUIPMENT_COLUMNS)) continue;
    items.equipment[r.slot] = r.game_key;
    const quality = qualityOf(r);
    if (quality) items.wornQuality![r.slot] = quality;
    if (r.locked) items.lockedSlots!.push(r.slot);
    if (r.slot === "ammo") items.ammo = Number(r.quantity);
  }
  return items;
}

/** The rarity, attack and defense of many pieces, one list for each column. */
function qualityArrays(pieces: (Quality | undefined)[]) {
  return [pieces.map((q) => q?.rarity ?? null), pieces.map((q) => q?.attack ?? 0), pieces.map((q) => q?.defense ?? 0)];
}

/** Items of the site have no game_key: the game never shows them, so it never deletes them either. */
const GAME_ITEM = "item_id in (select id from home_item where game_key is not null)";

/**
 * Writes the whole bag and gear over what the character had. Unknown keys are
 * left out. A locked item is a favourite of the site; its mark points at the
 * row, so it is taken off and put back with it.
 */
async function write(q: Queryable, h: Holders, items: PlayerItems): Promise<void> {
  const old = (await q.query<{ id: number }>(`select id from home_equipmentitem where equipment_id = $1 and ${GAME_ITEM}`, [h.equipmentId])).rows.map((r) => r.id);
  if (old.length > 0) {
    const cleared = Object.values(EQUIPMENT_COLUMNS).map((c) => `${c} = case when ${c} = any($2::bigint[]) then null else ${c} end`);
    await q.query(`update home_equipment set ${cleared.join(", ")} where id = $1`, [h.equipmentId, old]);
    await q.query("delete from home_favoriteequipmentitem where equipment_slot_id = any($1::bigint[])", [old]);
    await q.query(`delete from home_equipmentitem where id = any($1::bigint[])`, [old]);
  }
  await q.query(
    `delete from home_favoriteinventoryitem where inventory_slot_id in (select id from home_inventoryitem where inventory_id = $1 and ${GAME_ITEM})`, [h.inventoryId]);
  await q.query(`delete from home_inventoryitem where inventory_id = $1 and ${GAME_ITEM}`, [h.inventoryId]);
  if (items.bag.length > 0) {
    await q.query(
      `insert into home_inventoryitem (quantity, inventory_slot, item_id, inventory_id, ${PIECE_COLUMNS})
       select u.qty, u.place, i.id, $4, ${pieceValues("u.rarity", "u.attack", "u.defense")}
         from unnest($1::text[], $2::bigint[], $3::int[], $5::text[], $6::int[], $7::int[]) as u(key, qty, place, rarity, attack, defense)
         join ${ITEM_BY_KEY} i on i.game_key = u.key`,
      [items.bag.map((s) => s.id), items.bag.map((s) => s.qty), items.bag.map((_, i) => i), h.inventoryId, ...qualityArrays(items.bag.map((s) => s.quality))],
    );
    const locked = items.bag.flatMap((s, i) => (s.locked ? [i] : []));
    if (locked.length > 0) {
      await q.query(
        `insert into home_favoriteinventoryitem (favorited_at, inventory_slot_id, player_id)
         select now(), x.id, $1 from home_inventoryitem x where x.inventory_id = $2 and x.inventory_slot = any($3::int[]) and x.${GAME_ITEM}`,
        [h.playerId, h.inventoryId, locked]);
    }
  }
  const worn = Object.entries(items.equipment).filter(([slot]) => slot in EQUIPMENT_COLUMNS);
  if (worn.length === 0) return;
  const { rows } = await q.query<{ id: number; slot: string }>(
    `insert into home_equipmentitem (equipment_id, slot, item_id, quantity, ${PIECE_COLUMNS})
     select $4, u.slot, i.id, u.qty, ${pieceValues("u.rarity", "u.attack", "u.defense")}
       from unnest($1::text[], $2::text[], $3::bigint[], $5::text[], $6::int[], $7::int[]) as u(slot, key, qty, rarity, attack, defense)
       join ${ITEM_BY_KEY} i on i.game_key = u.key
     returning id, slot`,
    [worn.map(([slot]) => slot), worn.map(([, key]) => key), worn.map(([slot]) => (slot === "ammo" ? Math.max(items.ammo, 1) : 1)), h.equipmentId,
      ...qualityArrays(worn.map(([slot]) => items.wornQuality?.[slot]))],
  );
  if (rows.length === 0) return;
  const sets = rows.map((r, i) => `${EQUIPMENT_COLUMNS[r.slot]} = $${i + 2}`).join(", ");
  await q.query(`update home_equipment set ${sets} where id = $1`, [h.equipmentId, ...rows.map((r) => r.id)]);
  const kept = rows.filter((r) => items.lockedSlots?.includes(r.slot)).map((r) => r.id);
  if (kept.length > 0) {
    await q.query(
      "insert into home_favoriteequipmentitem (favorited_at, equipment_slot_id, player_id) select now(), id, $1 from unnest($2::bigint[]) as id",
      [h.playerId, kept]);
  }
}

/** Gives a character a bag and gear inside a transaction already open (a new character's starter kit). */
export async function writePlayerItems(q: Queryable, playerId: number, items: PlayerItems): Promise<void> {
  await write(q, await holders(q, playerId, true), items);
}

export class PgPlayerItemsRepository implements PlayerItemsRepository {
  constructor(private readonly db: Db) {}

  async load(playerId: number): Promise<PlayerItems> {
    return read(this.db, await holders(this.db, playerId, false));
  }

  update<T>(playerId: number, change: (items: PlayerItems) => T) {
    return this.db.transaction(async (client) => {
      // The character before the bag, the same order as when gold moves with it.
      await client.query("select 1 from home_player where id = $1 for no key update", [playerId]);
      const h = await holders(client, playerId, true);
      const items = await read(client, h);
      const before = JSON.stringify(items);
      const result = change(items);
      if (JSON.stringify(items) !== before) await write(client, h, items);
      return { items: cloneItems(items), result };
    });
  }

  destroy(playerId: number, change: (items: PlayerItems) => BagStack, nameOf: (key: string) => string) {
    return this.db.transaction(async (client) => {
      const done = await this.update(playerId, change);
      await client.query(
        "insert into home_itemdestroylog (item_name, quantity, destroyed_at, player_id) values ($1, $2, now(), $3)",
        [nameOf(done.result.id).slice(0, 100), done.result.qty, playerId]);
      return done;
    });
  }
}
