import type { Queryable } from "../../database/pool.js";
import type { City, Location, LocationMonster, Server, WorldRepository } from "./world.repository.js";

interface LocationRow {
  id: number;
  city_id: number;
  name: string;
  description: string;
  level_requirement: number;
  pos: number;
  image: string | null;
  pvp: boolean;
  temple: boolean;
}

const toLocation = (r: LocationRow): Location => ({
  id: r.id,
  cityId: r.city_id,
  name: r.name,
  description: r.description,
  levelRequirement: r.level_requirement,
  position: r.pos,
  image: r.image,
  pvp: r.pvp,
  temple: r.temple,
});

const LOCATION_COLUMNS = "id, city_id, name, description, level_requirement, pos, image, pvp, temple";

export class PgWorldRepository implements WorldRepository {
  constructor(private readonly db: Queryable) {}

  async listServers(): Promise<Server[]> {
    const { rows } = await this.db.query<{
      id: number; name: string; status: string; creation_date: Date; record_players_online: number;
    }>(`select id, name, status, creation_date, record_players_online from home_server order by id`);
    return rows.map((r) => ({
      id: r.id, name: r.name, status: r.status, createdAt: r.creation_date, recordPlayersOnline: r.record_players_online,
    }));
  }

  async listCities(): Promise<City[]> {
    const { rows } = await this.db.query<{
      id: number; name: string; description: string; posx: number; posy: number; posx_map: number; posy_map: number;
    }>(`select id, name, description, posx, posy, posx_map, posy_map from home_city order by id`);
    return rows.map((r) => ({
      id: r.id, name: r.name, description: r.description, x: r.posx, y: r.posy, mapX: r.posx_map, mapY: r.posy_map,
    }));
  }

  async listLocations(cityId?: number): Promise<Location[]> {
    const { rows } = cityId
      ? await this.db.query<LocationRow>(`select ${LOCATION_COLUMNS} from home_location where city_id = $1 order by pos, id`, [cityId])
      : await this.db.query<LocationRow>(`select ${LOCATION_COLUMNS} from home_location order by city_id, pos, id`);
    return rows.map(toLocation);
  }

  async findLocation(id: number): Promise<Location | null> {
    const { rows } = await this.db.query<LocationRow>(`select ${LOCATION_COLUMNS} from home_location where id = $1`, [id]);
    return rows[0] ? toLocation(rows[0]) : null;
  }

  async listLocationMonsters(locationId: number): Promise<LocationMonster[]> {
    const { rows } = await this.db.query<LocationMonster>(
      `select m.id, m.name, m.image, lm.quantity
         from home_locationmonster lm join home_monster m on m.id = lm.monster_id
        where lm.location_id = $1 and m.status = true order by m.health`,
      [locationId],
    );
    return rows;
  }
}
