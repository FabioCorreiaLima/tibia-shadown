import type { Queryable } from "../../database/pool.js";
import type { Npc, NpcRepository, NpcTrade } from "./npc.repository.js";

interface NpcRow { id: number; name: string; npc_type: string; location_id: number | null; status: boolean }
const toNpc = (r: NpcRow): Npc => ({ id: r.id, name: r.name, type: r.npc_type, locationId: r.location_id, active: r.status });

export class PgNpcRepository implements NpcRepository {
  constructor(private readonly db: Queryable) {}

  async list(locationId?: number): Promise<Npc[]> {
    const base = "select id, name, npc_type, location_id, status from home_npc where status = true";
    const { rows } = locationId
      ? await this.db.query<NpcRow>(`${base} and location_id = $1 order by name`, [locationId])
      : await this.db.query<NpcRow>(`${base} order by name`);
    return rows.map(toNpc);
  }

  async findById(id: number): Promise<Npc | null> {
    const { rows } = await this.db.query<NpcRow>(
      "select id, name, npc_type, location_id, status from home_npc where id = $1", [id],
    );
    return rows[0] ? toNpc(rows[0]) : null;
  }

  async findTrade(npcId: number): Promise<NpcTrade> {
    const [buys, sells] = await Promise.all([
      this.db.query<{ itens: unknown }>("select itens from home_npcitemsbuys where npc_id = $1 order by id limit 1", [npcId]),
      this.db.query<{ itens: unknown }>("select itens from home_npcitemssells where npc_id = $1 order by id limit 1", [npcId]),
    ]);
    return { npcId, buys: buys.rows[0]?.itens ?? [], sells: sells.rows[0]?.itens ?? [] };
  }
}
