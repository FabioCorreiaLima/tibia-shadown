/** A game world a character can be made in (home_server). */
export interface Server {
  id: number;
  name: string;
  status: string;
  createdAt: Date;
  recordPlayersOnline: number;
}

export interface WorldRepository {
  listServers(): Promise<Server[]>;
}
