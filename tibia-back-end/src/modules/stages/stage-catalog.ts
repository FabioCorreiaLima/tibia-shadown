import { NotFoundError } from "../../shared/errors.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import { GEM_RULES } from "../gems/gem.service.js";
import { GOLD_RULES } from "../gold/gold.service.js";
import type { LootService } from "../inventory/loot.service.js";
import { EXPERIENCE_RULES, stageShare } from "./run-experience.js";
import { HUNT_SECONDS } from "./stage-run.js";
import type { Stage, StageRepository } from "./stage.repository.js";

/** Stages and their drops only change by hand, on the site or in a migration. */
const STAGES_TTL_MS = 60_000;
const DROPS_TTL_MS = 5 * 60_000;

/** Which stages exist, what each one pays and what falls there: the same for every character. */
export class StageCatalog {
  private readonly allStages: TtlCache<Stage[]>;
  private readonly allDrops: TtlCache<Awaited<ReturnType<StageCatalog["readDrops"]>>>;

  constructor(
    private readonly stages: Pick<StageRepository, "list">,
    private readonly loot: Pick<LootService, "possibleLoot">,
    now: () => number = Date.now,
  ) {
    this.allStages = new TtlCache(STAGES_TTL_MS, now);
    this.allDrops = new TtlCache(DROPS_TTL_MS, now);
  }

  list(): Promise<Stage[]> {
    return this.allStages.get("all", () => this.stages.list());
  }

  async find(stageId: string): Promise<Stage | null> {
    return (await this.list()).find((s) => s.id === stageId) ?? null;
  }

  async require(stageId: string): Promise<Stage> {
    const stage = await this.find(stageId);
    if (!stage) throw new NotFoundError("Stage");
    return stage;
  }

  /** What the portal shows before the trip: how long the hunt is, what it pays and what can drop. */
  async info(stageId: string) {
    const stage = await this.require(stageId);
    return {
      stageId: stage.id,
      levelRequired: stage.levelRequired,
      huntSeconds: HUNT_SECONDS,
      experiencePerKill: EXPERIENCE_RULES.experiencePerKill * stageShare(stage.levelRequired),
      goldPerKill: GOLD_RULES.perKill,
      clearGems: GEM_RULES.stageClear,
      firstClearGems: GEM_RULES.firstClear,
      loot: await this.loot.possibleLoot(stage),
    };
  }

  /** Who drops what in every stage, for the item catalogue of the game. Kept for a while: it reads every list. */
  drops() {
    return this.allDrops.get("all", () => this.readDrops());
  }

  private async readDrops() {
    const stages = [];
    for (const stage of await this.list()) {
      if (!stage.available) continue;
      const { monsters, boss } = await this.loot.possibleLoot(stage);
      stages.push({
        stageId: stage.id,
        monsters: monsters.creatures.map((c) => ({ name: c.name, items: c.items.map((i) => i.id) })),
        boss: [...boss.materials, ...(boss.key ? [boss.key.id] : []), ...boss.items.map((i) => i.id)],
      });
    }
    return stages;
  }
}
