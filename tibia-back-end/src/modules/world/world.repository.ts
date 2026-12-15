/** The game world: servers, cities and hunting places. */
export interface Server {
  id: number;
  name: string;
  status: string;
  createdAt: Date;
  recordPlayersOnline: number;
}

export interface City {
  id: number;
  name: string;
  description: string;
  x: number;
  y: number;
  mapX: number;
  mapY: number;
}

export interface Location {
  id: number;
  cityId: number;
  name: string;
  description: string;
  levelRequirement: number;
  position: number;
  image: string | null;
  pvp: boolean;
  temple: boolean;
}

export interface LocationMonster {
  id: number;
  name: string;
  image: string | null;
  quantity: number;
}

export interface WorldRepository {
  listServers(): Promise<Server[]>;
  listCities(): Promise<City[]>;
  listLocations(cityId?: number): Promise<Location[]>;
  findLocation(id: number): Promise<Location | null>;
  listLocationMonsters(locationId: number): Promise<LocationMonster[]>;
}
