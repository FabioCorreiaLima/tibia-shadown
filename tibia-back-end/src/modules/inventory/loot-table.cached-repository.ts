import { TtlCache } from "../../shared/ttl-cache.js";
import type { LootTableRepository, StageCreature } from "./loot-table.repository.js";

/** A change made to a monster's list on the site shows in the hunts this long after, at most. */
const LISTS_TTL_MS = 60_000;

/** Keeps the monsters of each stage in memory: every hunt needs them more than once, and they rarely change. */
export class CachedLootTableRepository implements LootTableRepository {
  private readonly lists: TtlCache<StageCreature[]>;

  constructor(private readonly source: LootTableRepository, now: () => number = Date.now) {
    this.lists = new TtlCache(LISTS_TTL_MS, now);
  }

  forStage(stageId: string): Promise<StageCreature[]> {
    return this.lists.get(stageId, () => this.source.forStage(stageId));
  }
}
