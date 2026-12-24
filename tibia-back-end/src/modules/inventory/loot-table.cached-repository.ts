import { TtlCache } from "../../shared/ttl-cache.js";
import type { LootTableRepository, LootTableSource, StageCreature } from "./loot-table.repository.js";

/** A change made to a monster's list on the site shows in the hunts this long after, at most. */
const LISTS_TTL_MS = 60_000;

/** Keeps the monsters of every stage in memory: each hunt needs them more than once, and they rarely change. */
export class CachedLootTableRepository implements LootTableRepository {
  private readonly lists: TtlCache<Map<string, StageCreature[]>>;

  constructor(private readonly source: LootTableSource, now: () => number = Date.now) {
    this.lists = new TtlCache(LISTS_TTL_MS, now);
  }

  async forStage(stageId: string): Promise<StageCreature[]> {
    return (await this.lists.get("all", () => this.source.all())).get(stageId) ?? [];
  }
}
