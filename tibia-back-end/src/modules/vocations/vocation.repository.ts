import type { Queryable } from "../../database/pool.js";

export interface Vocation {
  id: number;
  name: string;
  description: string;
}

export interface VocationRepository {
  list(): Promise<Vocation[]>;
}

export class PgVocationRepository implements VocationRepository {
  constructor(private readonly db: Queryable) {}

  async list(): Promise<Vocation[]> {
    const { rows } = await this.db.query<Vocation>(`select id, name, description from home_vocation order by id`);
    return rows;
  }
}
