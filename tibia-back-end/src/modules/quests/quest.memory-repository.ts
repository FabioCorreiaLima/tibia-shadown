import type { Quest, QuestRepository } from "./quest.repository.js";

/** In-memory version for tests; `paid` reads the prizes already paid. */
export class InMemoryQuestRepository implements QuestRepository {
  constructor(private readonly quests: Quest[], private readonly paid: (playerId: number) => Promise<string[]>) {}

  async list() {
    return this.quests;
  }

  async claimed(playerId: number) {
    return this.paid(playerId);
  }
}
