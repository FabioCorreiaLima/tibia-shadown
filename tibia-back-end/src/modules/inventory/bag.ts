import { AppError } from "../../shared/errors.js";
import type { ContentItem } from "../content/content.repository.js";
import { rarityRank, type Quality } from "./item-quality.js";

/**
 * A character's bag and worn gear, in the shape the game keeps them: the bag is
 * an ordered list of stacks, the gear one item per body slot. The rules here are
 * the game's own (PlayerInventory), so both sides agree on every change; the
 * server's copy, kept in home_inventoryitem and home_equipmentitem, is the one
 * that counts.
 */
export interface BagStack {
  id: string;
  qty: number;
  /** Kept by the player: can be worn and used, but not thrown away, dismantled, sold or spent. */
  locked?: boolean;
  /** What makes this piece better than the ordinary item; missing on a common one. */
  quality?: Quality;
}

export interface PlayerItems {
  slots: number;
  bag: BagStack[];
  /** Slot -> item key. */
  equipment: Record<string, string>;
  /** Arrows or bolts in the ammo slot. */
  ammo: number;
  /** The slots whose worn item is locked. */
  lockedSlots?: string[];
  /** Slot -> what makes the worn piece better than the ordinary item. */
  wornQuality?: Record<string, Quality>;
}

export type ItemCatalog = Record<string, ContentItem>;

/** The game's body slots, each with its column in home_equipment. */
export const EQUIPMENT_COLUMNS: Record<string, string> = {
  weapon: "weapon_id",
  body: "armor_id",
  legs: "leg_id",
  boots: "boots_id",
  head: "helmet_id",
  shield: "shield_id",
  ring: "ring_id",
  amulet: "amulet_id",
  backpack: "backpack_id",
  ammo: "ammo_id",
  trinket: "trinket_id",
};

export const BAG_SLOTS = 20;

/** What a new character starts with (the game's old STARTER_BAG and STARTER_EQUIPMENT, with the items of the sheet that took their place). */
export function starterKit(): PlayerItems {
  return {
    slots: BAG_SLOTS,
    bag: [
      ["potion_health", 5], ["potion_mana", 3], ["potion_antidote", 1],
      ["rope", 1], ["torch", 6], ["escudo_basico", 1], ["capacete_basico", 1],
      ["varinha_basica", 1], ["arco_basico", 1], ["flecha_basica", 50], ["anel_do_tempo", 1], ["scroll_xp", 1],
    ].map(([id, qty]) => ({ id: id as string, qty: qty as number })),
    equipment: { weapon: "espada_basica", body: "camiseta_basica", legs: "calcas_basicas", boots: "botas_basicas", backpack: "mochila_da_sustentacao" },
    ammo: 0,
  };
}

export function cloneItems(items: PlayerItems): PlayerItems {
  return { slots: items.slots, bag: items.bag.map((s) => ({ ...s })), equipment: { ...items.equipment }, ammo: items.ammo, lockedSlots: [...items.lockedSlots ?? []], wornQuality: { ...items.wornQuality } };
}

/** What the game reads: the same keys as its save. */
export function itemsView(items: PlayerItems) {
  return { slots: items.slots, bag: items.bag.map((s) => ({ ...s })), equipment: { ...items.equipment }, ammo_count: items.ammo, equipment_locked: [...items.lockedSlots ?? []], equipment_quality: { ...items.wornQuality } };
}

function maxStack(catalog: ItemCatalog, key: string): number {
  const item = catalog[key];
  if (!item) return 1;
  if (item.slot && item.stack === undefined) return 1;
  return Math.max(1, item.stack ?? 1);
}

export function countOf(items: PlayerItems, key: string): number {
  return items.bag.filter((s) => s.id === key).reduce((sum, s) => sum + s.qty, 0);
}

/** The stacks of an item that can still take more of it. */
function openStacks(items: PlayerItems, key: string, stack: number): BagStack[] {
  return stack > 1 ? items.bag.filter((s) => s.id === key && s.qty < stack) : [];
}

export function canFit(items: PlayerItems, catalog: ItemCatalog, key: string, qty = 1): boolean {
  const stack = maxStack(catalog, key);
  const room = openStacks(items, key, stack).reduce((sum, s) => sum + stack - s.qty, 0);
  return items.bag.length + Math.ceil(Math.max(0, qty - room) / stack) <= items.slots;
}

/** Puts items in the bag, filling the stacks already there first; false, changing nothing, when they don't fit. */
export function addItem(items: PlayerItems, catalog: ItemCatalog, key: string, qty = 1, quality?: Quality): boolean {
  if (!catalog[key] || qty < 1 || !canFit(items, catalog, key, qty)) return false;
  const stack = maxStack(catalog, key);
  let left = qty;
  for (const entry of openStacks(items, key, stack)) {
    const put = Math.min(left, stack - entry.qty);
    entry.qty += put;
    left -= put;
  }
  // A stack holds at most `stack`, so a bigger amount (or several swords) takes more slots.
  while (left > 0) {
    const take = Math.min(left, stack);
    items.bag.push(bagStack(key, take, false, quality));
    left -= take;
  }
  return true;
}

/** The stacks of an item that can be spent, the most ordinary and the last ones first. */
function freeStacks(items: PlayerItems, key: string): BagStack[] {
  return items.bag.filter((s) => s.id === key && !s.locked).reverse()
    .sort((a, b) => rarityRank(a.quality?.rarity ?? "common") - rarityRank(b.quality?.rarity ?? "common"));
}

/** The place in the bag of the first of these stacks; -1 when there is none. */
export function plainestAt(items: PlayerItems, key: string): number {
  const [plainest] = freeStacks(items, key);
  return plainest ? items.bag.indexOf(plainest) : -1;
}

/**
 * Takes `qty` of an item from as many stacks as needed, the most ordinary and
 * the last ones first; false, changing nothing, without enough. Locked stacks don't count.
 */
export function removeItem(items: PlayerItems, key: string, qty = 1): boolean {
  const free = freeStacks(items, key);
  if (qty < 1 || free.reduce((sum, s) => sum + s.qty, 0) < qty) return false;
  let left = qty;
  for (const entry of free) {
    const take = Math.min(left, entry.qty);
    entry.qty -= take;
    left -= take;
  }
  items.bag = items.bag.filter((s) => s.qty > 0);
  return true;
}

function stackAt(items: PlayerItems, index: number): BagStack {
  const entry = Number.isInteger(index) ? items.bag[index] : undefined;
  if (!entry) throw new AppError("There is no item there", 404, "ITEM_NOT_IN_BAG");
  return entry;
}

export function removeAt(items: PlayerItems, index: number, qty: number): BagStack {
  const entry = stackAt(items, index);
  if (entry.locked) throw new AppError("This item is locked", 422, "ITEM_LOCKED");
  return takeAt(items, index, qty);
}

function takeAt(items: PlayerItems, index: number, qty: number): BagStack {
  const entry = stackAt(items, index);
  if (!Number.isInteger(qty) || qty < 1 || qty > entry.qty) throw new AppError("Invalid quantity", 422, "INVALID_QUANTITY");
  entry.qty -= qty;
  if (entry.qty <= 0) items.bag.splice(index, 1);
  return bagStack(entry.id, qty, false, entry.quality);
}

function bagStack(id: string, qty: number, locked: boolean, quality?: Quality): BagStack {
  return { id, qty, ...(locked && { locked }), ...(quality && { quality }) };
}

/** Empties the slot and returns what was worn there, ready for the bag; undefined when nothing was. */
function takeOff(items: PlayerItems, slot: string): BagStack | undefined {
  const key = items.equipment[slot];
  if (!key) return undefined;
  const taken = bagStack(key, slot === "ammo" ? Math.max(items.ammo, 1) : 1, setSlotLock(items, slot, false), items.wornQuality?.[slot]);
  delete items.equipment[slot];
  delete items.wornQuality?.[slot];
  if (slot === "ammo") items.ammo = 0;
  return taken;
}

/** Locks or frees what is worn in the slot; returns how it was. */
function setSlotLock(items: PlayerItems, slot: string, locked: boolean): boolean {
  const others = (items.lockedSlots ?? []).filter((s) => s !== slot);
  const was = others.length !== (items.lockedSlots ?? []).length;
  items.lockedSlots = locked ? [...others, slot] : others;
  return was;
}

export function lockAt(items: PlayerItems, index: number, locked: boolean) {
  const entry = stackAt(items, index);
  if (locked) entry.locked = true;
  else delete entry.locked;
}

export function lockWorn(items: PlayerItems, slot: string, locked: boolean) {
  if (!items.equipment[slot]) throw new AppError("Nothing is worn there", 404, "NOTHING_WORN");
  setSlotLock(items, slot, locked);
}

/** Why this character can't wear the item; null when it can. */
function equipProblem(catalog: ItemCatalog, key: string, level: number, vocation: string): string | null {
  const item = catalog[key];
  if (!item) return "Unknown item";
  if (item.vocations.length > 0 && !item.vocations.includes(vocation)) return "Not for this vocation";
  if (level < (item.level || 1)) return `Needs level ${item.level}`;
  return null;
}

/** Wears the bag item at `index`, putting what was worn there in its place. */
export function equip(items: PlayerItems, catalog: ItemCatalog, index: number, level: number, vocation: string) {
  const entry = stackAt(items, index);
  const slot = catalog[entry.id]?.slot ?? "";
  if (!slot || !(slot in EQUIPMENT_COLUMNS)) throw new AppError("This item can't be worn", 422, "NOT_WEARABLE");
  const problem = equipProblem(catalog, entry.id, level, vocation);
  if (problem) throw new AppError(problem, 422, "CANNOT_WEAR");
  const previous = takeOff(items, slot);
  items.bag.splice(index, 1, ...(previous ? [previous] : []));
  setSlotLock(items, slot, entry.locked === true);
  items.equipment[slot] = entry.id;
  if (entry.quality) items.wornQuality = { ...items.wornQuality, [slot]: entry.quality };
  if (slot === "ammo") items.ammo = entry.qty;
}

export function unequip(items: PlayerItems, slot: string) {
  if (!items.equipment[slot]) throw new AppError("Nothing is worn there", 404, "NOTHING_WORN");
  if (items.bag.length >= items.slots) throw new AppError("The bag is full", 422, "BAG_FULL");
  items.bag.push(takeOff(items, slot)!);
}

/** Drag and drop: puts the stack at `from` in front of `to`. */
export function moveInBag(items: PlayerItems, from: number, to: number) {
  const entry = stackAt(items, from);
  if (!Number.isInteger(to) || to < 0) throw new AppError("Invalid place", 422, "INVALID_INDEX");
  if (from === to) return;
  items.bag.splice(from, 1);
  items.bag.splice(Math.min(to, items.bag.length), 0, entry);
}

/** Spends one consumable; returns its key. */
export function useAt(items: PlayerItems, catalog: ItemCatalog, index: number): string {
  const entry = stackAt(items, index);
  if (catalog[entry.id]?.type !== "consumable") throw new AppError("This item can't be used", 422, "NOT_USABLE");
  takeAt(items, index, 1);
  return entry.id;
}

/** Bows and crossbows shoot what is in the ammo slot; spears and stars are thrown (the game asks the same in ItemDatabase.uses_ammo). */
export function usesAmmo(weapon: string | undefined | null): boolean {
  return !!weapon && /^(arco|besta)_/.test(weapon);
}
