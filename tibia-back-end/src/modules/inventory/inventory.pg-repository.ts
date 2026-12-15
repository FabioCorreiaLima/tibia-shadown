import type { Queryable } from "../../database/pool.js";
import type { Bag, InventoryRepository, ItemBonus, WornItem } from "./inventory.repository.js";

interface ItemRowBase {
  id: number;
  quantity: number;
  item_id: number;
  item_name: string;
  item_type: string;
  image: string | null;
  bonus_equipment_attack: number;
  bonus_equipment_defense: number;
  bonus_equipment_magic: number;
  bonus_equipment_slots: number;
  bonus_potion_heal_amount: number;
  bonus_potion_mana_amount: number;
}

const BONUS_COLUMNS = `x.bonus_equipment_attack, x.bonus_equipment_defense, x.bonus_equipment_magic,
  x.bonus_equipment_slots, x.bonus_potion_heal_amount, x.bonus_potion_mana_amount`;

const bonusOf = (r: ItemRowBase): ItemBonus => ({
  attack: r.bonus_equipment_attack,
  defense: r.bonus_equipment_defense,
  magic: r.bonus_equipment_magic,
  slots: r.bonus_equipment_slots,
  healAmount: r.bonus_potion_heal_amount,
  manaAmount: r.bonus_potion_mana_amount,
});

const itemOf = (r: ItemRowBase) => ({ id: r.item_id, name: r.item_name, type: r.item_type, image: r.image });

export class PgInventoryRepository implements InventoryRepository {
  constructor(private readonly db: Queryable) {}

  async findBag(playerId: number): Promise<Bag> {
    const inv = await this.db.query<{ id: number; slots: number }>(
      `select id, slots from home_inventory where player_id = $1 order by id limit 1`, [playerId],
    );
    const inventory = inv.rows[0];
    if (!inventory) return { inventoryId: null, slots: 0, items: [] };
    const { rows } = await this.db.query<ItemRowBase & { inventory_slot: number }>(
      `select x.id, x.quantity, x.inventory_slot, x.item_id, i.name as item_name, i.item_type, i.image, ${BONUS_COLUMNS}
         from home_inventoryitem x join home_item i on i.id = x.item_id
        where x.inventory_id = $1 order by x.inventory_slot`,
      [inventory.id],
    );
    return {
      inventoryId: inventory.id,
      slots: inventory.slots,
      items: rows.map((r) => ({ id: r.id, slot: r.inventory_slot, quantity: r.quantity, item: itemOf(r), bonus: bonusOf(r) })),
    };
  }

  async findEquipment(playerId: number): Promise<WornItem[]> {
    const { rows } = await this.db.query<ItemRowBase & { slot: string }>(
      `select x.id, x.quantity, x.slot, x.item_id, i.name as item_name, i.item_type, i.image, ${BONUS_COLUMNS}
         from home_equipment e
         join home_equipmentitem x on x.equipment_id = e.id
         join home_item i on i.id = x.item_id
        where e.player_id = $1 order by x.slot`,
      [playerId],
    );
    return rows.map((r) => ({ id: r.id, slot: r.slot, quantity: r.quantity, item: itemOf(r), bonus: bonusOf(r) }));
  }
}
