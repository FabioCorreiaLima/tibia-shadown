import type { WorldRepository } from "./world.repository.js";

export class WorldService {
  constructor(private readonly world: WorldRepository) {}

  servers() { return this.world.listServers(); }
}
