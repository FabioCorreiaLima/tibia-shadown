import type { Db, Queryable } from "../../database/pool.js";
import { PIECE_COLUMNS, pieceQuality, pieceValues, qualityColumns, type QualityRow } from "../../shared/item-bonus.js";
import { BAG_SLOTS, cloneItems, EQUIPMENT_COLUMNS, type BagStack, type PlayerItems } from "./bag.js";
import type { PlayerItemsRepository } from "./player-items.repository.js";

/** One home_item row per game key, even if a key was ever written twice. */
const ITEM_BY_KEY = `(select distinct on (game_key) id, game_key from home_item where game_key is not null order by game_key, id)`;

/** The character's home_inventory and home_equipment rows. */
interface Holders {
  playerId: number;
  inventoryId: number;
  equipmentId: number;
  slots: number;
}

/** What the tables hold: the items as the game reads them, and the row of each one. */
interface Stored {
  items: PlayerItems;
  /** In the order of `items.bag`. */
  bag: { id: number; place: number }[];
  worn: { id: number; slot: string }[];
}

/** Finds the character's holders, making them if missing; locks them when asked. */
async function holders(q: Queryable, playerId: number, lock: boolean): Promise<Holders> {
  const find = async () => (await q.query<Holders>(
    `select i.player_id as "playerId", i.id as "inventoryId", e.id as "equipmentId", i.slots
       from home_inventory i join home_equipment e on e.player_id = i.player_id
      where i.player_id = $1${lock ? " for update" : ""}`, [playerId])).rows[0];
  const found = await find();
  if (found) return found;
  await q.query("insert into home_inventory (slots, player_id) values ($1, $2) on conflict (player_id) do nothing", [BAG_SLOTS, playerId]);
  await q.query("insert into home_equipment (player_id) values ($1) on conflict (player_id) do nothing", [playerId]);
  return (await find())!;
}

async function read(q: Queryable, h: Holders): Promise<Stored> {
  // Items of the site have no game_key: the game never sees them, so it never changes them either.
  const { rows } = await q.query<{ id: number; slot: string | null; place: number; game_key: string; quantity: number; locked: boolean } & QualityRow>(
    `select x.id, null as slot, x.inventory_slot as place, i.game_key, x.quantity, ${qualityColumns("x")},
            exists (select 1 from home_favoriteinventoryitem f where f.inventory_slot_id = x.id) as locked
       from home_inventoryitem x join home_item i on i.id = x.item_id
      where x.inventory_id = $1 and i.game_key is not null
      union all
     select x.id, x.slot, 0, i.game_key, x.quantity, ${qualityColumns("x")},
            exists (select 1 from home_favoriteequipmentitem f where f.equipment_slot_id = x.id)
       from home_equipmentitem x join home_item i on i.id = x.item_id
      where x.equipment_id = $2 and i.game_key is not null
      order by place, id`, [h.inventoryId, h.equipmentId]);
  const items: PlayerItems = { slots: h.slots || BAG_SLOTS, bag: [], equipment: {}, ammo: 0, lockedSlots: [], wornQuality: {} };
  const stored: Stored = { items, bag: [], worn: [] };
  for (const r of rows) {
    const quality = pieceQuality(r);
    if (r.slot === null) {
      stored.bag.push({ id: r.id, place: r.place });
      items.bag.push({ id: r.game_key, qty: Number(r.quantity), ...(r.locked && { locked: true }), ...(quality && { quality }) });
      continue;
    }
    if (!(r.slot in EQUIPMENT_COLUMNS)) continue;
    stored.worn.push({ id: r.id, slot: r.slot });
    items.equipment[r.slot] = r.game_key;
    if (quality) items.wornQuality![r.slot] = quality;
    if (r.locked) items.lockedSlots!.push(r.slot);
    if (r.slot === "ammo") items.ammo = Number(r.quantity);
  }
  return stored;
}

/** The rarity, attack and defense of many pieces, one list for each column. */
function qualityArrays(pieces: BagStack[]) {
  return [pieces.map((p) => p.quality?.rarity ?? null), pieces.map((p) => p.quality?.attack ?? 0), pieces.map((p) => p.quality?.defense ?? 0)];
}

const sameStack = (a: BagStack | undefined, b: BagStack | undefined) =>
  a?.id === b?.id && a?.qty === b?.qty && !a?.locked === !b?.locked
  && a?.quality?.rarity === b?.quality?.rarity && a?.quality?.attack === b?.quality?.attack && a?.quality?.defense === b?.quality?.defense;

/** What is worn in a slot, in the shape of a bag stack. */
function wornStack(items: PlayerItems, slot: string): BagStack | undefined {
  const id = items.equipment[slot];
  return id === undefined ? undefined : {
    id, qty: slot === "ammo" ? Math.max(items.ammo, 1) : 1, locked: items.lockedSlots?.includes(slot), quality: items.wornQuality?.[slot],
  };
}

/** The two tables of pieces: whose they are, where the piece goes, and the site's favourites that mark it as locked. */
const BAG = { table: "home_inventoryitem", holder: "inventory_id", place: "inventory_slot", type: "int", marks: "home_favoriteinventoryitem", mark: "inventory_slot_id" };
const WORN = { table: "home_equipmentitem", holder: "equipment_id", place: "slot", type: "text", marks: "home_favoriteequipmentitem", mark: "equipment_slot_id" };

/** Adds pieces and the marks of the locked ones. Unknown keys are left out. */
async function insertPieces<P extends string | number>(q: Queryable, t: typeof BAG, h: Holders, holderId: number, pieces: { place: P; stack: BagStack }[]) {
  if (pieces.length === 0) return [];
  const stacks = pieces.map((p) => p.stack);
  const { rows } = await q.query<{ id: number; place: P }>(
    `insert into ${t.table} (${t.holder}, ${t.place}, item_id, quantity, ${PIECE_COLUMNS})
     select $1, u.place, i.id, u.qty, ${pieceValues("u.rarity", "u.attack", "u.defense")}
       from unnest($2::${t.type}[], $3::text[], $4::bigint[], $5::text[], $6::int[], $7::int[]) as u(place, key, qty, rarity, attack, defense)
       join ${ITEM_BY_KEY} i on i.game_key = u.key
     returning id, ${t.place} as place`,
    [holderId, pieces.map((p) => p.place), stacks.map((s) => s.id), stacks.map((s) => s.qty), ...qualityArrays(stacks)]);
  const locked = new Set(pieces.filter((p) => p.stack.locked).map((p) => p.place));
  if (locked.size > 0) {
    await q.query(`insert into ${t.marks} (favorited_at, ${t.mark}, player_id) select now(), id, $1 from unnest($2::bigint[]) as id`,
      [h.playerId, rows.filter((r) => locked.has(r.place)).map((r) => r.id)]);
  }
  return rows;
}

async function deletePieces(q: Queryable, t: typeof BAG, ids: number[], anyLocked: boolean) {
  if (ids.length === 0) return;
  if (anyLocked) await q.query(`delete from ${t.marks} where ${t.mark} = any($1::bigint[])`, [ids]);
  await q.query(`delete from ${t.table} where id = any($1::bigint[])`, [ids]);
}

async function writeBag(q: Queryable, h: Holders, stored: Stored, bag: BagStack[]) {
  const kept = (i: number) => stored.bag[i]?.place === i && sameStack(stored.items.bag[i], bag[i]);
  const gone = stored.bag.flatMap((row, i) => (kept(i) ? [] : [{ id: row.id, locked: stored.items.bag[i]!.locked }]));
  await deletePieces(q, BAG, gone.map((g) => g.id), gone.some((g) => g.locked));
  await insertPieces(q, BAG, h, h.inventoryId, bag.flatMap((stack, i) => (kept(i) ? [] : [{ place: i, stack }])));
}

async function writeWorn(q: Queryable, h: Holders, stored: Stored, items: PlayerItems) {
  const slots = Object.keys(EQUIPMENT_COLUMNS).filter((slot) => !sameStack(wornStack(stored.items, slot), wornStack(items, slot)));
  if (slots.length === 0) return;
  const gone = stored.worn.filter((w) => slots.includes(w.slot)).map((w) => w.id);
  const added = await insertPieces(q, WORN, h, h.equipmentId, slots.flatMap((slot) => {
    const stack = wornStack(items, slot);
    return stack ? [{ place: slot, stack }] : [];
  }));
  const idOf = new Map(added.map((r) => [r.place, r.id]));
  // An emptied slot is cleared only when it held an item of the game.
  const sets = slots.map((slot, i) => {
    const column = EQUIPMENT_COLUMNS[slot]!;
    return `${column} = coalesce($${i + 3}::bigint, case when ${column} = any($2::bigint[]) then null else ${column} end)`;
  });
  await q.query(`update home_equipment set ${sets.join(", ")} where id = $1`, [h.equipmentId, gone, ...slots.map((slot) => idOf.get(slot) ?? null)]);
  await deletePieces(q, WORN, gone, slots.some((slot) => stored.items.lockedSlots?.includes(slot)));
}

/**
 * Brings the tables from what they hold to `items`, touching only the pieces
 * that changed: moving a potion doesn't rewrite the whole bag and gear.
 */
async function write(q: Queryable, h: Holders, stored: Stored, items: PlayerItems): Promise<void> {
  await writeBag(q, h, stored, items.bag);
  await writeWorn(q, h, stored, items);
}

/** Gives a character a bag and gear inside a transaction already open (a new character's starter kit). */
export async function writePlayerItems(q: Queryable, playerId: number, items: PlayerItems): Promise<void> {
  const h = await holders(q, playerId, true);
  await write(q, h, await read(q, h), items);
}

export class PgPlayerItemsRepository implements PlayerItemsRepository {
  constructor(private readonly db: Db) {}

  async load(playerId: number): Promise<PlayerItems> {
    return (await read(this.db, await holders(this.db, playerId, false))).items;
  }

  update<T>(playerId: number, change: (items: PlayerItems) => T) {
    return this.db.transaction(async (client) => {
      // The character before the bag, the same order as when gold moves with it.
      await client.query("select 1 from home_player where id = $1 for no key update", [playerId]);
      const h = await holders(client, playerId, true);
      const stored = await read(client, h);
      const items = structuredClone(stored.items);
      const result = change(items);
      await write(client, h, stored, items);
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
