import type { Page, Pagination } from "../../shared/http/pagination.js";
import type { ItemSummary } from "../items/item.repository.js";

export interface Monster {
  id: number;
  name: string;
  health: number;
  attack: number | null;
  defense: number | null;
  experience: number | null;
  gold: number | null;
  race: string | null;
  image: string | null;
}

export interface MonsterDetails extends Monster {
  description: string | null;
  behaviour: string | null;
  strong: string | null;
  weakness: string | null;
  immune: string | null;
}

export interface LootEntry {
  item: ItemSummary;
  chance: number;
  min: number;
  max: number;
}

export interface MonsterFilter extends Pagination {
  search?: string;
}

export interface MonsterRepository {
  list(filter: MonsterFilter): Promise<Page<Monster>>;
  findById(id: number): Promise<MonsterDetails | null>;
  listLoot(monsterId: number): Promise<LootEntry[]>;
}
