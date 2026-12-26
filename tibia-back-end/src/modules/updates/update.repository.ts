import type { Db } from "../../database/pool.js";

/** What changed in a version of the game, for the players to read. */
export interface UpdateNote {
  date: Date;
  /** The first line is the title. */
  text: string;
}

/** The notes of the game in home_updatelog; the ones of the old site have another type. */
export interface UpdateRepository {
  latest(most: number): Promise<UpdateNote[]>;
}

export class PgUpdateRepository implements UpdateRepository {
  constructor(private readonly db: Db) {}

  async latest(most: number) {
    const { rows } = await this.db.query<UpdateNote>(
      "select date, description as text from home_updatelog where update_type = 'game' and status = 'published' order by date desc, id desc limit $1", [most]);
    return rows;
  }
}
