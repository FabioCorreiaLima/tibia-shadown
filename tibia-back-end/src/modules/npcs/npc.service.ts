import { NotFoundError } from "../../shared/errors.js";
import type { NpcRepository } from "./npc.repository.js";

export class NpcService {
  constructor(private readonly npcs: NpcRepository) {}

  list(locationId?: number) { return this.npcs.list(locationId); }

  async get(id: number) {
    const npc = await this.npcs.findById(id);
    if (!npc) throw new NotFoundError("NPC");
    return { ...npc, trade: await this.npcs.findTrade(id) };
  }
}
