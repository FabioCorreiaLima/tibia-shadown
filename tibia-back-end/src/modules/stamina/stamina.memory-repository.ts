import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { StaminaRepository, StoredStamina } from "./stamina.repository.js";

/** In-memory version for tests. */
export class InMemoryStaminaRepository implements StaminaRepository, Snapshottable {
  private readonly rows = new Map<number, StoredStamina>();

  snapshot() {
    return snapshotOf(this.rows);
  }

  async find(playerId: number) {
    return this.rows.get(playerId) ?? null;
  }

  async save(playerId: number, stamina: StoredStamina) {
    this.rows.set(playerId, { ...stamina, potionDay: this.rows.get(playerId)?.potionDay ?? null });
  }

  async drankPotion(playerId: number, _item: string, day: string) {
    const row = this.rows.get(playerId);
    if (row) this.rows.set(playerId, { ...row, potionDay: day });
  }
}
