import type { Queryable } from "../../database/pool.js";
import type { Server, WorldRepository } from "./world.repository.js";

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
}
