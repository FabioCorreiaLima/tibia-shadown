import { NotFoundError } from "../../shared/errors.js";
import type { WorldRepository } from "./world.repository.js";

export class WorldService {
  constructor(private readonly world: WorldRepository) {}

  servers() { return this.world.listServers(); }
  cities() { return this.world.listCities(); }
  locations(cityId?: number) { return this.world.listLocations(cityId); }

  async location(id: number) {
    const location = await this.world.findLocation(id);
    if (!location) throw new NotFoundError("Location");
    return { ...location, monsters: await this.world.listLocationMonsters(id) };
  }
}
