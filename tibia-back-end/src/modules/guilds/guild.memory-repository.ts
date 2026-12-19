import type { Snapshottable } from "../../database/unit-of-work.js";
import type {
  GuildMemberRow, GuildMembership, GuildPlayer, GuildRepository, GuildRequestRow, GuildSummary,
} from "./guild.repository.js";

interface Guild { id: number; name: string; description: string; leaderId: number; deleted: boolean }
interface Member { playerId: number; guildId: number; name: string; level: number; role: "leader" | "member"; order: number }
interface Request { id: number; guildId: number; playerId: number; name: string; level: number }

/** Guilds kept in memory, for the tests. */
export class InMemoryGuildRepository implements GuildRepository, Snapshottable {
  private readonly guilds = new Map<number, Guild>();
  private readonly memberRows = new Map<number, Member>();
  private readonly requestRows = new Map<number, Request>();
  private nextId = 1;
  readonly log: Array<{ guildId: number; action: string; by: number }> = [];

  snapshot() {
    const guilds = new Map([...this.guilds].map(([k, v]) => [k, { ...v }] as const));
    const members = new Map([...this.memberRows].map(([k, v]) => [k, { ...v }] as const));
    const requests = new Map([...this.requestRows].map(([k, v]) => [k, { ...v }] as const));
    const nextId = this.nextId;
    const logSize = this.log.length;
    return () => {
      this.guilds.clear(); for (const [k, v] of guilds) this.guilds.set(k, v);
      this.memberRows.clear(); for (const [k, v] of members) this.memberRows.set(k, v);
      this.requestRows.clear(); for (const [k, v] of requests) this.requestRows.set(k, v);
      this.nextId = nextId;
      this.log.length = logSize;
    };
  }

  /** Puts a player straight into a guild, creating it if needed (for chat tests). */
  add(playerId: number, guildId: number, name: string) {
    if (!this.guilds.has(guildId)) this.guilds.set(guildId, { id: guildId, name, description: "", leaderId: playerId, deleted: false });
    this.memberRows.set(playerId, { playerId, guildId, name: `#${playerId}`, level: 1, role: "member", order: this.nextId++ });
  }

  async membershipOf(playerId: number): Promise<GuildMembership | null> {
    const m = this.memberRows.get(playerId);
    const g = m ? this.guilds.get(m.guildId) : undefined;
    return m && g && !g.deleted ? { guildId: g.id, name: g.name, role: m.role } : null;
  }

  async list(search: string) {
    const q = search.trim().toLowerCase();
    return [...this.guilds.values()]
      .filter((g) => !g.deleted && g.name.toLowerCase().includes(q))
      .sort((a, b) => a.name.localeCompare(b.name))
      .map((g) => this.summary(g));
  }

  async find(guildId: number) {
    const g = this.guilds.get(guildId);
    return g && !g.deleted ? this.summary(g) : null;
  }

  async members(guildId: number): Promise<GuildMemberRow[]> {
    return [...this.memberRows.values()]
      .filter((m) => m.guildId === guildId)
      .sort((a, b) => a.order - b.order)
      .map(({ playerId, name, level, role }) => ({ playerId, name, level, role }));
  }

  async requests(guildId: number) {
    return [...this.requestRows.values()].filter((r) => r.guildId === guildId).map((r) => this.requestRow(r));
  }

  async requestOf(playerId: number) {
    const r = [...this.requestRows.values()].find((x) => x.playerId === playerId);
    return r ? this.requestRow(r) : null;
  }

  async findRequest(requestId: number) {
    const r = this.requestRows.get(requestId);
    return r ? this.requestRow(r) : null;
  }

  async nameTaken(name: string) {
    return [...this.guilds.values()].some((g) => g.name.toLowerCase() === name.toLowerCase());
  }

  async create(leader: GuildPlayer, name: string, description: string) {
    if (await this.nameTaken(name)) return null;
    if (this.memberRows.has(leader.id)) return null;
    const id = this.nextId++;
    this.guilds.set(id, { id, name, description, leaderId: leader.id, deleted: false });
    this.memberRows.set(leader.id, { playerId: leader.id, guildId: id, name: leader.name, level: leader.level, role: "leader", order: this.nextId++ });
    this.removeRequestsOf(leader.id);
    this.log.push({ guildId: id, action: "create", by: leader.id });
    return id;
  }

  async addRequest(player: GuildPlayer, guildId: number) {
    if (this.memberRows.has(player.id) || [...this.requestRows.values()].some((r) => r.playerId === player.id)) return false;
    const id = this.nextId++;
    this.requestRows.set(id, { id, guildId, playerId: player.id, name: player.name, level: player.level });
    return true;
  }

  async removeRequest(requestId: number) {
    this.requestRows.delete(requestId);
  }

  async accept(requestId: number, byPlayerId: number) {
    const r = this.requestRows.get(requestId);
    if (!r || this.memberRows.has(r.playerId)) return false;
    this.requestRows.delete(requestId);
    this.memberRows.set(r.playerId, { playerId: r.playerId, guildId: r.guildId, name: r.name, level: r.level, role: "member", order: this.nextId++ });
    this.log.push({ guildId: r.guildId, action: "join", by: byPlayerId });
    return true;
  }

  async leave(playerId: number, byPlayerId: number, action: "leave" | "kick") {
    const m = this.memberRows.get(playerId);
    if (!m) return;
    this.memberRows.delete(playerId);
    const g = this.guilds.get(m.guildId)!;
    this.log.push({ guildId: g.id, action, by: byPlayerId });
    const rest = await this.members(g.id);
    if (rest.length === 0) {
      g.deleted = true;
      for (const r of [...this.requestRows.values()]) if (r.guildId === g.id) this.requestRows.delete(r.id);
    } else if (m.role === "leader") {
      const next = this.memberRows.get(rest[0].playerId)!;
      next.role = "leader";
      g.leaderId = next.playerId;
    }
  }

  private removeRequestsOf(playerId: number) {
    for (const r of [...this.requestRows.values()]) if (r.playerId === playerId) this.requestRows.delete(r.id);
  }

  private summary(g: Guild): GuildSummary {
    const members = [...this.memberRows.values()].filter((m) => m.guildId === g.id);
    const leader = members.find((m) => m.playerId === g.leaderId);
    return { id: g.id, name: g.name, description: g.description, leaderName: leader?.name ?? "", members: members.length };
  }

  private requestRow(r: Request): GuildRequestRow {
    return { id: r.id, guildId: r.guildId, guildName: this.guilds.get(r.guildId)?.name ?? "", playerId: r.playerId, name: r.name, level: r.level };
  }
}
