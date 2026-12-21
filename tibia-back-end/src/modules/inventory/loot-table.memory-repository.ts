import type { LootTableRepository, StageCreature } from "./loot-table.repository.js";

/** In-memory version for tests: the same creatures in every stage. */
export class InMemoryLootTableRepository implements LootTableRepository {
  constructor(public creatures: StageCreature[] = []) {}

  async forStage(): Promise<StageCreature[]> {
    return this.creatures;
  }
}
