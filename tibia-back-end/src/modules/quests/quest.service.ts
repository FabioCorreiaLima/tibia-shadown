import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError, NotFoundError } from "../../shared/errors.js";
import { TtlCache } from "../../shared/ttl-cache.js";
import type { BestiaryRepository } from "../bestiary/bestiary.repository.js";
import type { GoldService } from "../gold/gold.service.js";
import type { PlayerItemsService } from "../inventory/player-items.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { SkillService } from "../skills/skill.service.js";
import type { StageRepository } from "../stages/stage.repository.js";
import type { Quest, QuestRepository } from "./quest.repository.js";

/** The story only changes in a migration or by hand. */
const STORY_TTL_MS = 60_000;

interface QuestDeps {
  quests: QuestRepository;
  bestiary: Pick<BestiaryRepository, "kills">;
  stages: Pick<StageRepository, "listDanger">;
  players: PlayerService;
  gold: GoldService;
  skills: SkillService;
  items: PlayerItemsService;
  /** A chapter pays everything it promises or nothing. */
  uow: UnitOfWork;
  now?: () => number;
}

/**
 * The story of the game, told one chapter at a time by Mestra Iara. Nothing is
 * written while a chapter goes on: how far it is comes from the monsters beaten
 * and the stages won, so what was done before it opened counts too.
 */
export class QuestService {
  private readonly story: TtlCache<Quest[]>;

  constructor(private readonly deps: QuestDeps) {
    this.story = new TtlCache(STORY_TTL_MS, deps.now);
  }

  async status(accountId: number, playerId: number) {
    await this.deps.players.getOwned(accountId, playerId);
    return this.statusOf(playerId);
  }

  /** Pays the chapter the character is in and opens the next one. */
  async claim(accountId: number, playerId: number, key: string) {
    const { players, uow, gold, skills, items } = this.deps;
    const story = await this.chapters();
    return uow.run(async () => {
      const player = await players.lockOwned(accountId, playerId);
      const quest = story.find((q) => q.key === key);
      if (!quest) throw new NotFoundError("Mission", "QUEST_NOT_FOUND");
      const current = await this.currentOf(playerId, story);
      if (current?.key !== key) throw new AppError("This is not the mission you are in", 409, "QUEST_NOT_CURRENT");
      if (player.level < quest.requiredLevel) throw new AppError(`This mission asks for level ${quest.requiredLevel}`, 403, "LEVEL_TOO_LOW");
      if (await this.progressOf(playerId, quest) < quest.amount) throw new AppError("The mission is not done yet", 409, "QUEST_NOT_DONE");
      const bag = quest.items.length > 0 ? await items.give(playerId, quest.items) : null;
      const balance = await gold.grant(playerId, quest.gold, "quest", quest.key);
      const training = await skills.reward(playerId, quest.training);
      const experience = await players.grantExperience(playerId, quest.experience);
      return { claimed: key, gold: balance, items: bag, training, experience, quests: await this.statusOf(playerId) };
    });
  }

  private async statusOf(playerId: number) {
    const story = await this.chapters();
    const current = await this.currentOf(playerId, story);
    const place = current ? story.indexOf(current) : story.length;
    return {
      /** How many chapters are done; the next one is the current. */
      done: place,
      progress: current ? Math.min(current.amount, await this.progressOf(playerId, current)) : 0,
      chapters: story.map(({ gold, experience, training, items, ...quest }) => ({ ...quest, reward: { gold, experience, training, items } })),
    };
  }

  /** The first chapter not paid yet; undefined when the story is over. */
  private async currentOf(playerId: number, story: Quest[]) {
    const claimed = new Set(await this.deps.quests.claimed(playerId));
    return story.find((q) => !claimed.has(q.key));
  }

  private async progressOf(playerId: number, { kind, target }: Quest) {
    if (kind === "kills") return (await this.deps.bestiary.kills(playerId)).find((k) => k.key === target)?.kills ?? 0;
    const stage = (await this.deps.stages.listDanger(playerId)).find((s) => s.stageId === target);
    return (kind === "clear" ? stage?.wins : stage?.bestCleared) ?? 0;
  }

  private chapters() {
    return this.story.get("all", () => this.deps.quests.list());
  }
}
