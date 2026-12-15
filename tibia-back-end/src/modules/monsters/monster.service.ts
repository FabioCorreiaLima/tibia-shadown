import { NotFoundError } from "../../shared/errors.js";
import type { MonsterFilter, MonsterRepository } from "./monster.repository.js";

export class MonsterService {
  constructor(private readonly monsters: MonsterRepository) {}

  list(filter: MonsterFilter) { return this.monsters.list(filter); }

  async get(id: number) {
    const monster = await this.monsters.findById(id);
    if (!monster) throw new NotFoundError("Monster");
    return { ...monster, loot: await this.monsters.listLoot(id) };
  }
}
