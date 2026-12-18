import type { Queryable } from "../../database/pool.js";
import type { GuildMembership, GuildRepository } from "./guild.repository.js";

/** Reads home_guildmember and home_guild. A deleted guild counts as no guild. */
export class PgGuildRepository implements GuildRepository {
  constructor(private readonly db: Queryable) {}

  async membershipOf(playerId: number): Promise<GuildMembership | null> {
    const { rows } = await this.db.query<{ id: string | number; name: string }>(
      `select g.id, g.name
         from home_guildmember m
         join home_guild g on g.id = m.guild_id
        where m.player_id = $1 and not g.is_deleted
        limit 1`,
      [playerId],
    );
    const row = rows[0];
    return row ? { guildId: Number(row.id), name: row.name } : null;
  }
}
