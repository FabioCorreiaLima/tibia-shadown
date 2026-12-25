import { AppError } from "../../shared/errors.js";
import { bagStack, stackAt, type BagStack, type ItemCatalog, type PlayerItems } from "./bag.js";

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

/** Bows and crossbows shoot what is in the ammo slot; spears and stars are thrown (the game asks the same in ItemDatabase.uses_ammo). */
export function usesAmmo(weapon: string | undefined | null): boolean {
  return !!weapon && /^(arco|besta)_/.test(weapon);
}
