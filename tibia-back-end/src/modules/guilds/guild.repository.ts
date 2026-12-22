/** The guild a character belongs to, as far as the online world needs it. */
export interface GuildMembership {
  guildId: number;
  name: string;
  role: GuildRole;
}

export type GuildRole = "leader" | "member";

export interface GuildSummary {
  id: number;
  name: string;
  description: string;
  leaderName: string;
  members: number;
}

export interface GuildMemberRow {
  playerId: number;
  name: string;
  level: number;
  vocation: string | null;
  role: GuildRole;
}

export interface GuildRequestRow {
  id: number;
  guildId: number;
  guildName: string;
  playerId: number;
  name: string;
  level: number;
  vocation: string | null;
}

/** A character as the guild tables need it: id, name, level and vocation. */
export interface GuildPlayer {
  id: number;
  name: string;
  level: number;
  vocation: string | null;
}

/**
 * Guilds in home_guild, home_guildmember, home_guildjoinrequest and home_guildlog.
 * A deleted guild (is_deleted) counts as no guild; its name stays taken.
 */
export interface GuildRepository {
  membershipOf(playerId: number): Promise<GuildMembership | null>;
  list(search: string): Promise<GuildSummary[]>;
  /** Makes other changes to this guild wait until the current unit of work ends. */
  lock(guildId: number): Promise<void>;
  find(guildId: number): Promise<GuildSummary | null>;
  members(guildId: number): Promise<GuildMemberRow[]>;
  requests(guildId: number): Promise<GuildRequestRow[]>;
  requestOf(playerId: number): Promise<GuildRequestRow | null>;
  findRequest(requestId: number): Promise<GuildRequestRow | null>;
  nameTaken(name: string): Promise<boolean>;
  /** Creates the guild with the player as leader; null when the name was taken meanwhile. */
  create(leader: GuildPlayer, name: string, description: string, serverId: number): Promise<number | null>;
  /** False when the player already asked a guild or is in one. */
  addRequest(player: GuildPlayer, guildId: number): Promise<boolean>;
  removeRequest(requestId: number): Promise<void>;
  /** Turns the request into a membership; false when the player joined somewhere meanwhile. */
  accept(requestId: number, byPlayerId: number): Promise<boolean>;
  /**
   * Takes the player out of the guild. A leader who leaves passes the guild to the
   * oldest member; the last one to leave closes it.
   */
  leave(playerId: number, byPlayerId: number, action: "leave" | "kick"): Promise<void>;
}
