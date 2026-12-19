import { NoopUnitOfWork, type UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { GemService } from "../gems/gem.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import type { GuildRepository } from "./guild.repository.js";

export const GUILD_RULES = {
  /** Gems to found a guild; given back if the name was taken at the same moment. */
  createCost: 20,
  maxMembers: 30,
  nameMin: 3,
  nameMax: 20,
  descriptionMax: 200,
} as const;

const NAME = /^[\p{L}\p{N} ]+$/u;

/** Creating, joining and leaving guilds. Each step checks who the character is and their role. */
export class GuildService {
  /** Told when a character joins or leaves, so the online world can update its guild chat. */
  onMembershipChange: (playerId: number) => void = () => {};

  constructor(
    private readonly guilds: GuildRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    /** Founding a guild takes the gems and creates it in one transaction. */
    private readonly uow: UnitOfWork = new NoopUnitOfWork(),
  ) {}

  list(search: string) {
    return this.guilds.list(search);
  }

  async mine(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const membership = await this.guilds.membershipOf(playerId);
    if (!membership) {
      return { rules: GUILD_RULES, guild: null, role: null, members: [], requests: [], pendingRequest: await this.guilds.requestOf(playerId) };
    }
    const [guild, members, requests] = await Promise.all([
      this.guilds.find(membership.guildId),
      this.guilds.members(membership.guildId),
      membership.role === "leader" ? this.guilds.requests(membership.guildId) : Promise.resolve([]),
    ]);
    return { rules: GUILD_RULES, guild, role: membership.role, members, requests, pendingRequest: null };
  }

  async create(accountId: number, playerId: number, rawName: string, rawDescription: string) {
    const player = await this.players.getOwned(accountId, playerId);
    const name = rawName.trim().replace(/\s+/g, " ");
    const description = rawDescription.trim().slice(0, GUILD_RULES.descriptionMax);
    if (name.length < GUILD_RULES.nameMin || name.length > GUILD_RULES.nameMax || !NAME.test(name)) {
      throw new AppError("The guild name must have 3 to 20 letters, numbers or spaces", 422, "GUILD_NAME_INVALID");
    }
    if (await this.guilds.membershipOf(playerId)) throw new AppError("Leave your guild first", 409, "ALREADY_IN_GUILD");
    if (await this.guilds.nameTaken(name)) throw new AppError("This guild name is taken", 409, "GUILD_NAME_TAKEN");
    const ref = `guild:${playerId}:${Date.now()}`;
    // The welcome gems come before the transaction, so it only moves the price.
    await this.gems.ensureWelcome(playerId);
    // Taking the gems and creating the guild are one transaction: a taken name or a failure gives the gems back by itself.
    await this.uow.run(async (tx) => {
      await this.gems.spendGuild(playerId, GUILD_RULES.createCost, ref, tx);
      const id = await this.guilds.create(this.asGuildPlayer(player), name, description, player.serverId ?? 1, tx);
      if (id === null) throw new AppError("This guild name is taken", 409, "GUILD_NAME_TAKEN");
    });
    this.onMembershipChange(playerId);
    return this.mine(accountId, playerId);
  }

  async request(accountId: number, playerId: number, guildId: number) {
    const player = await this.players.getOwned(accountId, playerId);
    if (await this.guilds.membershipOf(playerId)) throw new AppError("Leave your guild first", 409, "ALREADY_IN_GUILD");
    const guild = await this.guilds.find(guildId);
    if (!guild) throw new AppError("Guild not found", 404, "GUILD_NOT_FOUND");
    if (guild.members >= GUILD_RULES.maxMembers) throw new AppError("This guild is full", 422, "GUILD_FULL");
    if (!(await this.guilds.addRequest(this.asGuildPlayer(player), guildId))) {
      throw new AppError("You already asked to join a guild", 409, "REQUEST_EXISTS");
    }
    return this.mine(accountId, playerId);
  }

  async cancelRequest(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const pending = await this.guilds.requestOf(playerId);
    if (pending) await this.guilds.removeRequest(pending.id);
    return this.mine(accountId, playerId);
  }

  async answer(accountId: number, playerId: number, requestId: number, accept: boolean) {
    const guildId = await this.leaderGuild(accountId, playerId);
    const request = await this.guilds.findRequest(requestId);
    if (!request || request.guildId !== guildId) throw new AppError("Request not found", 404, "REQUEST_NOT_FOUND");
    if (accept) {
      const guild = await this.guilds.find(guildId);
      if ((guild?.members ?? 0) >= GUILD_RULES.maxMembers) throw new AppError("This guild is full", 422, "GUILD_FULL");
      if (!(await this.guilds.accept(requestId, playerId))) {
        throw new AppError("That character joined another guild", 409, "ALREADY_IN_GUILD");
      }
      this.onMembershipChange(request.playerId);
    } else {
      await this.guilds.removeRequest(requestId);
    }
    return this.mine(accountId, playerId);
  }

  async leave(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    if (!(await this.guilds.membershipOf(playerId))) throw new AppError("You are not in a guild", 409, "NO_GUILD");
    await this.guilds.leave(playerId, playerId, "leave");
    this.onMembershipChange(playerId);
    return this.mine(accountId, playerId);
  }

  async remove(accountId: number, playerId: number, memberId: number) {
    const guildId = await this.leaderGuild(accountId, playerId);
    if (memberId === playerId) throw new AppError("Use leave to leave your own guild", 422, "CANNOT_REMOVE_SELF");
    const target = await this.guilds.membershipOf(memberId);
    if (!target || target.guildId !== guildId) throw new AppError("Member not found", 404, "MEMBER_NOT_FOUND");
    await this.guilds.leave(memberId, playerId, "kick");
    this.onMembershipChange(memberId);
    return this.mine(accountId, playerId);
  }

  private async leaderGuild(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const membership = await this.guilds.membershipOf(playerId);
    if (!membership || membership.role !== "leader") throw new AppError("Only the guild leader can do this", 403, "NOT_GUILD_LEADER");
    return membership.guildId;
  }

  private asGuildPlayer(p: Player) {
    return { id: p.id, name: p.name, level: p.level };
  }
}
