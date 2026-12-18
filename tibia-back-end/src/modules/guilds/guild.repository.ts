/** The guild a character belongs to, as far as the online world needs it. */
export interface GuildMembership {
  guildId: number;
  name: string;
}

/** Reads guild membership. Creating, joining and leaving guilds come later. */
export interface GuildRepository {
  membershipOf(playerId: number): Promise<GuildMembership | null>;
}

/** Keeps memberships in memory, for tests. */
export class InMemoryGuildRepository implements GuildRepository {
  private readonly members = new Map<number, GuildMembership>();

  add(playerId: number, guildId: number, name: string) {
    this.members.set(playerId, { guildId, name });
  }

  async membershipOf(playerId: number) {
    return this.members.get(playerId) ?? null;
  }
}
