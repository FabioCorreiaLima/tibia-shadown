import type { ItemSummary } from "../items/item.repository.js";

/** Extra stats an item rolled when it dropped (the bonus_* columns). */
export interface ItemBonus {
  attack: number;
  defense: number;
  magic: number;
  slots: number;
  healAmount: number;
  manaAmount: number;
}

export interface BagEntry {
  id: number;
  slot: number;
  quantity: number;
  item: ItemSummary;
  bonus: ItemBonus;
}

export interface Bag {
  inventoryId: number | null;
  slots: number;
  items: BagEntry[];
}

export interface WornItem {
  id: number;
  slot: string;
  quantity: number;
  item: ItemSummary;
  bonus: ItemBonus;
}

/** Read access to what a character carries (home_inventory*, home_equipment*). */
export interface InventoryRepository {
  findBag(playerId: number): Promise<Bag>;
  findEquipment(playerId: number): Promise<WornItem[]>;
}
