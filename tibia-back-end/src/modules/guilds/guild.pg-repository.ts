import type { Db, Queryable } from "../../database/pool.js";
import { containing } from "../../shared/text.js";
import type {
  GuildMemberRow, GuildMembership, GuildPlayer, GuildRepository, GuildRequestRow, GuildRole, GuildSummary,
} from "./guild.repository.js";

const SUMMARY = `
  select g.id, g.name, g.description, coalesce(l.name, '') as leader_name,
         (select count(*) from home_guildmember m where m.guild_id = g.id)::int as members
    from home_guild g left join home_player l on l.id = g.leader_id
   where not g.is_deleted`;

const REQUEST = `
  select r.id, r.guild_id, g.name as guild_name, r.player_id, p.name, p.level, v.name as vocation
    from home_guildjoinrequest r
    join home_guild g on g.id = r.guild_id
    join home_player p on p.id = r.player_id
    left join home_vocation v on v.id = p.vocation_id`;

type SummaryRow = { id: string | number; name: string; description: string; leader_name: string; members: number };
type RequestRow = { id: string | number; guild_id: string | number; guild_name: string; player_id: string | number; name: string; level: number; vocation: string | null };

const toSummary = (r: SummaryRow): GuildSummary => ({
  id: Number(r.id), name: r.name, description: r.description, leaderName: r.leader_name, members: r.members,
});
const toRequest = (r: RequestRow): GuildRequestRow => ({
  id: Number(r.id), guildId: Number(r.guild_id), guildName: r.guild_name, playerId: Number(r.player_id), name: r.name, level: r.level, vocation: r.vocation,
});

/** Reads and writes the guild tables the old site created; a deleted guild counts as no guild. */
export class PgGuildRepository implements GuildRepository {
  constructor(private readonly db: Db) {}

  async membershipOf(playerId: number): Promise<GuildMembership | null> {
    const { rows } = await this.db.query<{ id: string | number; name: string; role: string }>(
      `select g.id, g.name, m.role
         from home_guildmember m
         join home_guild g on g.id = m.guild_id
        where m.player_id = $1 and not g.is_deleted
        limit 1`,
      [playerId],
    );
    const row = rows[0];
    return row ? { guildId: Number(row.id), name: row.name, role: row.role === "leader" ? "leader" : "member" } : null;
  }

  async list(search: string) {
    const { rows } = await this.db.query<SummaryRow>(
      `${SUMMARY} and g.name ilike $1 order by g.name limit 50`, [containing(search)]);
    return rows.map(toSummary);
  }

  async lock(guildId: number) {
    await this.db.query("select 1 from home_guild where id = $1 for no key update", [guildId]);
  }

  async find(guildId: number) {
    const { rows } = await this.db.query<SummaryRow>(`${SUMMARY} and g.id = $1`, [guildId]);
    return rows[0] ? toSummary(rows[0]) : null;
  }

  async members(guildId: number): Promise<GuildMemberRow[]> {
    const { rows } = await this.db.query<{ player_id: string | number; name: string; level: number; vocation: string | null; role: string }>(
      `select m.player_id, p.name, p.level, v.name as vocation, m.role
         from home_guildmember m join home_player p on p.id = m.player_id
         left join home_vocation v on v.id = p.vocation_id
        where m.guild_id = $1 order by m.id`, [guildId]);
    return rows.map((r) => ({ playerId: Number(r.player_id), name: r.name, level: r.level, vocation: r.vocation, role: (r.role === "leader" ? "leader" : "member") as GuildRole }));
  }

  async requests(guildId: number) {
    const { rows } = await this.db.query<RequestRow>(`${REQUEST} where r.guild_id = $1 order by r.requested_at`, [guildId]);
    return rows.map(toRequest);
  }

  async requestOf(playerId: number) {
    const { rows } = await this.db.query<RequestRow>(`${REQUEST} where r.player_id = $1`, [playerId]);
    return rows[0] ? toRequest(rows[0]) : null;
  }

  async findRequest(requestId: number) {
    const { rows } = await this.db.query<RequestRow>(`${REQUEST} where r.id = $1`, [requestId]);
    return rows[0] ? toRequest(rows[0]) : null;
  }

  async nameTaken(name: string) {
    const { rowCount } = await this.db.query("select 1 from home_guild where lower(name) = lower($1)", [name]);
    return (rowCount ?? 0) > 0;
  }

  create(leader: GuildPlayer, name: string, description: string, serverId: number) {
    return this.db.transaction(async (c) => {
      const taken = await c.query("select 1 from home_guild where lower(name) = lower($1)", [name]);
      const member = await c.query("select 1 from home_guildmember where player_id = $1", [leader.id]);
      if (taken.rowCount || member.rowCount) return null;
      const { rows } = await c.query<{ id: string | number }>(
        `insert into home_guild (name, description, creation_date, is_deleted, leader_id, server_id, logo)
         values ($1, $2, now(), false, $3, $4, '') returning id`, [name, description, leader.id, serverId]);
      const guildId = Number(rows[0].id);
      await c.query(
        "insert into home_guildmember (role, personal_description, guild_id, player_id) values ('leader', '', $1, $2)",
        [guildId, leader.id]);
      await c.query("delete from home_guildjoinrequest where player_id = $1", [leader.id]);
      await this.log(c, guildId, "create", leader.id, `Criou a guilda ${name}`);
      return guildId;
    });
  }

  async addRequest(player: GuildPlayer, guildId: number) {
    const { rowCount } = await this.db.query(
      `insert into home_guildjoinrequest (status, requested_at, guild_id, player_id)
       select 'pending', now(), $1, $2
        where not exists (select 1 from home_guildmember where player_id = $2)
       on conflict (player_id) do nothing`, [guildId, player.id]);
    return (rowCount ?? 0) > 0;
  }

  async removeRequest(requestId: number) {
    await this.db.query("delete from home_guildjoinrequest where id = $1", [requestId]);
  }

  accept(requestId: number, byPlayerId: number) {
    return this.db.transaction(async (c) => {
      const { rows } = await c.query<{ guild_id: string | number; player_id: string | number }>(
        "delete from home_guildjoinrequest where id = $1 returning guild_id, player_id", [requestId]);
      const r = rows[0];
      if (!r) return false;
      const added = await c.query(
        `insert into home_guildmember (role, personal_description, guild_id, player_id)
         values ('member', '', $1, $2) on conflict (player_id) do nothing`, [r.guild_id, r.player_id]);
      if (!added.rowCount) return false;
      await this.log(c, Number(r.guild_id), "join", byPlayerId, `Aceitou o personagem ${r.player_id}`);
      return true;
    });
  }

  leave(playerId: number, byPlayerId: number, action: "leave" | "kick") {
    return this.db.transaction(async (c) => {
      const { rows } = await c.query<{ guild_id: string | number; role: string }>(
        "delete from home_guildmember where player_id = $1 returning guild_id, role", [playerId]);
      const m = rows[0];
      if (!m) return;
      const guildId = Number(m.guild_id);
      await this.log(c, guildId, action, byPlayerId, action === "kick" ? `Tirou o personagem ${playerId}` : "Saiu da guilda");
      const next = await c.query<{ id: string | number; player_id: string | number }>(
        "select id, player_id from home_guildmember where guild_id = $1 order by id limit 1", [guildId]);
      if (!next.rows[0]) {
        await c.query("update home_guild set is_deleted = true, deletion_date = now() where id = $1", [guildId]);
        await c.query("delete from home_guildjoinrequest where guild_id = $1", [guildId]);
        await this.log(c, guildId, "close", byPlayerId, "A guilda fechou");
      } else if (m.role === "leader") {
        await c.query("update home_guildmember set role = 'leader' where id = $1", [next.rows[0].id]);
        await c.query("update home_guild set leader_id = $2 where id = $1", [guildId, next.rows[0].player_id]);
      }
    });
  }

  private async log(c: Queryable, guildId: number, action: string, by: number, details: string) {
    await c.query(
      "insert into home_guildlog (action_type, details, timestamp, guild_id, performed_by_id) values ($1, $2, now(), $3, $4)",
      [action, details, guildId, by]);
  }
}
